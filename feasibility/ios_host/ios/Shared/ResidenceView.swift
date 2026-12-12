import Darwin
import CryptoKit
import SplatKit
import UIKit

private struct ResidenceCase: Decodable {
    enum LaunchError: LocalizedError {
        case invalidWaypoint

        var errorDescription: String? {
            "Pass --waypoint followed by a zero-based index in residence-route.json."
        }
    }

    struct Route: Decodable {
        struct Waypoint: Decodable {
            let seconds: Double
            let position: [Float]
            let yawRadians: Float
            let pitchRadians: Float
        }

        let periodSeconds: Double
        let waypoints: [Waypoint]

        func pose(at elapsed: Double) -> CameraPose {
            let t = elapsed.truncatingRemainder(dividingBy: periodSeconds)
            let index = min(waypoints.lastIndex(where: { $0.seconds <= t }) ?? 0, waypoints.count - 2)
            let a = waypoints[index]
            let b = waypoints[index + 1]
            let u = (t - a.seconds) / (b.seconds - a.seconds)
            let blend = Float(u * u * (3 - 2 * u))
            func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * blend }
            let yaw = atan2(sin(b.yawRadians - a.yawRadians), cos(b.yawRadians - a.yawRadians))
            return CameraPose(x: mix(a.position[0], b.position[0]),
                              y: mix(a.position[1], b.position[1]),
                              z: mix(a.position[2], b.position[2]),
                              yaw: a.yawRadians + yaw * blend,
                              pitch: mix(a.pitchRadians, b.pitchRadians))
        }
    }

    let id: String
    let sceneSha256: String
    let warmupSeconds: Double
    let route: Route
    let sceneFile: String
    let position: [Float]
    let initialYawRadians: Float
    let pitchRadians: Float
    let verticalFovDegrees: Float
    let renderScale: Float
    let shDegree: Int
    let splatBudget: Int
    let fpsCap: Float

    func launchPose(arguments: [String]) throws -> CameraPose {
        var coordinates = position
        var yaw = initialYawRadians
        var pitch = pitchRadians
        if let option = arguments.firstIndex(of: "--waypoint") {
            guard arguments.indices.contains(option + 1),
                  let index = Int(arguments[option + 1]),
                  route.waypoints.indices.contains(index) else {
                throw LaunchError.invalidWaypoint
            }
            let point = route.waypoints[index]
            coordinates = point.position
            yaw = point.yawRadians
            pitch = point.pitchRadians
        }
        guard coordinates.count == 3 else { throw CocoaError(.fileReadCorruptFile) }
        return CameraPose(x: coordinates[0], y: coordinates[1], z: coordinates[2],
                          yaw: yaw, pitch: pitch)
    }

    static func read() throws -> Self {
        guard let url = Bundle.main.url(forResource: "residence-route", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let settings = try decoder.decode(Self.self, from: Data(contentsOf: url))
        let points = settings.route.waypoints
        guard settings.route.periodSeconds > 0, points.count >= 2,
              points.first?.seconds == 0, points.last?.seconds == settings.route.periodSeconds,
              points.allSatisfy({ $0.position.count == 3 && $0.position.allSatisfy(\.isFinite)
                  && $0.seconds.isFinite && $0.yawRadians.isFinite && $0.pitchRadians.isFinite }),
              zip(points, points.dropFirst()).allSatisfy({ $0.seconds < $1.seconds }),
              points.first?.position == points.last?.position,
              points.first?.yawRadians == points.last?.yawRadians,
              points.first?.pitchRadians == points.last?.pitchRadians else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return settings
    }
}

final class ResidenceView: UIView, SplatViewDelegate {
    private let splats = SplatMetalView(frame: .zero)
    private var caseDocument: Any = NSNull()
    private var settings: ResidenceCase?
    private var clock: Timer?
    private var navigationStart: TimeInterval?
    private var runRequested = false
    private var duration = 120.0
    private var manualInputs = 0
    private var sceneLoads = 0
    private var lastSecond = -1
    private var checkpoints: [[String: Any]] = []
    private var idleBeforeRun = false
    private var measuredSize = CGSize.zero
    private var samples: [[String: Any]] = []
    private var loadStarted: TimeInterval = 0
    private var uploadedAfter: Double?
    private var firstFrameAfter: Double?
    var host = "native"
    var resultURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("route-result.json")
    }

    private func hardwareIdentifier() -> String {
        if let model = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return "simulator/" + model
        }
        var system = utsname()
        uname(&system)
        let capacity = MemoryLayout.size(ofValue: system.machine)
        return withUnsafePointer(to: &system.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: capacity) {
                String(cString: $0)
            }
        }
    }

    static func memoryBytes() -> Any {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? NSNumber(value: info.resident_size) : NSNull()
    }
    private var started = false
    private var running = false
    private var start: CameraPose?
    private(set) var ready = false
    private(set) var status = "Waiting for Metal"
    var onStatus: (() -> Void)?
    var nativeTouchLook = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        splats.frame = bounds
        splats.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        splats.delegate = self
        splats.touchLookEnabled = false
        addSubview(splats)
        let notifications = NotificationCenter.default
        notifications.addObserver(self, selector: #selector(sceneActivated(_:)),
                                  name: UIScene.didActivateNotification, object: nil)
        notifications.addObserver(self, selector: #selector(sceneDeactivated(_:)),
                                  name: UIScene.willDeactivateNotification, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view only") }

    deinit {
        if runRequested { finishRoute("disposed") }
        NotificationCenter.default.removeObserver(self)
        clock?.invalidate()
        if runRequested { UIApplication.shared.isIdleTimerDisabled = idleBeforeRun }
        splats.release()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setActive(window?.windowScene?.activationState == .foregroundActive)
    }

    @objc private func sceneActivated(_ notification: Notification) {
        if (notification.object as? UIScene) === window?.windowScene, window != nil {
            setActive(true)
        }
    }

    @objc private func sceneDeactivated(_ notification: Notification) {
        if (notification.object as? UIScene) === window?.windowScene, window != nil {
            setActive(false)
        }
    }

    private func setActive(_ active: Bool) {
        guard splats.isAvailable else {
            report("SplatKit Metal unavailable")
            return
        }
        guard active != running else { return }
        running = active
        if active {
            splats.resume()
            if !started {
                started = true
                load()
            }
        } else {
            if runRequested { finishRoute("interrupted") }
            splats.pause()
        }
    }

    private func load() {
        do {
            let settings = try ResidenceCase.read()
            let documents = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                         appropriateFor: nil, create: false)
            var scene = documents.appendingPathComponent(settings.sceneFile)
            if !FileManager.default.fileExists(atPath: scene.path),
               let bundled = Bundle.main.url(forResource: "residence-1m", withExtension: "spz") {
                try FileManager.default.copyItem(at: bundled, to: scene)
            }
            guard FileManager.default.isReadableFile(atPath: scene.path) else {
                report("Missing Documents/\(settings.sceneFile)")
                return
            }
            let bytes = try Data(contentsOf: scene, options: .mappedIfSafe)
            let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            guard hash == settings.sceneSha256 else {
                report("Scene SHA256 mismatch")
                return
            }
            self.settings = settings
            if let url = Bundle.main.url(forResource: "residence-route", withExtension: "json") {
                caseDocument = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            }
            let pose = try settings.launchPose(arguments: ProcessInfo.processInfo.arguments)
            start = pose
            splats.sourceFrame = .rub
            splats.maxShDegree = settings.shDegree
            splats.shDegree = settings.shDegree
            splats.splatBudget = settings.splatBudget
            splats.renderScale = settings.renderScale
            splats.maxFramesPerSecond = settings.fpsCap
            splats.setLens(LensSettings(fieldOfViewDegrees: settings.verticalFovDegrees))
            splats.cameraPose = pose
            splats.cameraPoseInterval = 0.2
            report("Loading \(settings.sceneFile) on \(splats.gpuDescription)")
            loadStarted = ProcessInfo.processInfo.systemUptime
            sceneLoads += 1
            splats.loadWorld(file: scene)
        } catch {
            report("Could not start Residence: \(error.localizedDescription)")
        }
    }

    func look() -> Bool {
        guard ready, running else { return false }
        manualInputs += 1
        if runRequested { finishRoute("manual_input") }
        splats.look(deltaYaw: .pi / 12, deltaPitch: 0)
        NSLog("Residence: Look requested (+15° yaw)")
        return true
    }

    func look(yaw: Float, pitch: Float) {
        guard ready, running else { return }
        manualInputs += 1
        if runRequested { finishRoute("manual_input") }
        splats.look(deltaYaw: yaw, deltaPitch: pitch)
    }

    var snapshot: [String: Any] {
        let pose = splats.cameraPose
        return ["session": ObjectIdentifier(self).hashValue, "running": running, "ready": ready, "text": status, "loads": sceneLoads,
                "manual_inputs": manualInputs, "x": pose.x, "y": pose.y, "z": pose.z,
                "yaw": pose.yaw, "pitch": pose.pitch,
                "width_px": (splats.layer as! CAMetalLayer).drawableSize.width,
                "height_px": (splats.layer as! CAMetalLayer).drawableSize.height]
    }

    func forward() {
        guard ready, running else { return }
        manualInputs += 1
        if runRequested { finishRoute("manual_input") }
        splats.walk(forward: 0.5, right: 0)
    }

    func startRoute(seconds: Double = 120) {
        guard ready, running, !runRequested, let settings else { return }
        measuredSize = bounds.size
        runRequested = true
        manualInputs = 0
        lastSecond = -1
        checkpoints = []
        samples = []
        let arguments = ProcessInfo.processInfo.arguments
        duration = seconds
        if let index = arguments.firstIndex(of: "--duration"), arguments.indices.contains(index + 1),
           let value = Double(arguments[index + 1]), value.isFinite, value > 0 { duration = value }
        splats.touchLookEnabled = false
        splats.cameraPoseInterval = 0
        splats.cameraPose = settings.route.pose(at: 0)
        idleBeforeRun = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        navigationStart = ProcessInfo.processInfo.systemUptime + settings.warmupSeconds
        report("Route warmup")
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.advanceRoute()
        }
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }

    private func advanceRoute() {
        guard let settings, let navigationStart else { return }
        guard bounds.size == measuredSize else { finishRoute("resized"); return }
        let elapsed = ProcessInfo.processInfo.systemUptime - navigationStart
        guard elapsed >= 0 else { return }
        let time = min(elapsed, duration)
        let pose = settings.route.pose(at: time)
        splats.cameraPose = pose
        let second = Int(time)
        if second != lastSecond {
            lastSecond = second
            let stats = splats.readStats()
            samples.append([
                "seconds": time, "sdk_fps": stats.fps, "sdk_present_timing": stats.presentTiming,
                "sdk_latest_gpu_ms": stats.gpuMillis > 0 ? NSNumber(value: stats.gpuMillis) : NSNull(),
                "resident_memory_bytes": Self.memoryBytes(),
                "thermal_state": ProcessInfo.processInfo.thermalState.rawValue,
                "low_power_mode": ProcessInfo.processInfo.isLowPowerModeEnabled,
                "battery_state": UIDevice.current.batteryState.rawValue,
                "battery_level": UIDevice.current.batteryLevel,
                "width_px": (splats.layer as! CAMetalLayer).drawableSize.width,
                "height_px": (splats.layer as! CAMetalLayer).drawableSize.height,
                "loaded_splats": stats.splatCount, "sh_degree": stats.loadedShDegree
            ])
            checkpoints.append(["seconds": time, "x": pose.x, "y": pose.y, "z": pose.z,
                                "yaw": pose.yaw, "pitch": pose.pitch])
            status = "Route \(second) / \(Int(duration)) s"
            onStatus?()
        }
        if elapsed >= duration { finishRoute("completed") }
    }

    private func finishRoute(_ outcome: String) {
        guard runRequested else { return }
        clock?.invalidate()
        clock = nil
        runRequested = false
        UIApplication.shared.isIdleTimerDisabled = idleBeforeRun
        splats.cameraPoseInterval = 0.2
        splats.touchLookEnabled = nativeTouchLook
        let report: [String: Any] = [
            "case": caseDocument,
            "hardware_identifier": hardwareIdentifier(),
            "host": host, "output": "CAMetalLayer / UiKitView when Flutter",
            "ios": UIDevice.current.systemVersion, "model": UIDevice.current.model,
            "bundle_id": Bundle.main.bundleIdentifier ?? "",
            "build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") ?? "",
            "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "",
            "gpu": splats.gpuDescription,
            "sdk": "0.1.0-beta.4",
            "samples": samples,
            "load_request_to_uploaded_seconds": uploadedAfter ?? NSNull(),
            "load_request_to_first_gpu_frame_seconds": firstFrameAfter ?? NSNull(),
            "scene_credit": "Residence | A Place That Never Existed by Mike Gezin / Gezin Studio, https://superspl.at/scene/79758e9e, CC BY 4.0 https://creativecommons.org/licenses/by/4.0/. Reduced to one million splats, SH 0, rotated coordinates and converted to SPZ v3.",
            "status": outcome, "route": settings?.id ?? "", "duration_seconds": duration,
            "scene_sha256": settings?.sceneSha256 ?? "", "scene_load_count": sceneLoads,
            "manual_input_count": manualInputs, "checkpoints": checkpoints,
            "loaded_splats": splats.readStats().splatCount, "sh_degree": splats.readStats().loadedShDegree
        ]
        do {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
                .write(to: documents.appendingPathComponent("route-result.json"), options: .atomic)
            self.report("Route \(outcome)")
        } catch { self.report("Route result write failed: \(error.localizedDescription)") }
    }

    private func report(_ text: String) {
        status = text
        NSLog("Residence: %@", text)
        onStatus?()
    }

    func splatView(_ view: SplatMetalView, worldReady count: Int) {
        uploadedAfter = ProcessInfo.processInfo.systemUptime - loadStarted
        if let start { view.cameraPose = start }
        report("Uploaded \(count) splats")
    }

    func splatView(_ view: SplatMetalView, worldFrameReady count: Int) {
        firstFrameAfter = ProcessInfo.processInfo.systemUptime - loadStarted
        UIDevice.current.isBatteryMonitoringEnabled = true
        ready = true
        view.touchLookEnabled = nativeTouchLook
        if ProcessInfo.processInfo.arguments.contains("--route") { startRoute() }
        report("First Metal frame: \(count) splats, SH \(view.readStats().loadedShDegree)")
    }

    func splatView(_ view: SplatMetalView, cameraPoseChanged pose: CameraPose) {
        guard ready, !runRequested else { return }
        NSLog("Residence: pose x=%.3f y=%.3f z=%.3f yaw=%.3f pitch=%.3f",
              pose.x, pose.y, pose.z, pose.yaw, pose.pitch)
    }

    func splatView(_ view: SplatMetalView, worldFailed message: String) {
        if runRequested { finishRoute("failed") }
        ready = false
        view.touchLookEnabled = false
        report("World load failed: \(message)")
    }

    func splatView(_ view: SplatMetalView, gpuFailed message: String) {
        if runRequested { finishRoute("failed") }
        ready = false
        view.touchLookEnabled = false
        report("GPU failed: \(message)")
    }
}
