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
            let position: [Float]
            let yawRadians: Float
            let pitchRadians: Float
        }

        let waypoints: [Waypoint]
    }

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
        return try decoder.decode(Self.self, from: Data(contentsOf: url))
    }
}

final class ResidenceView: UIView, SplatViewDelegate {
    private let splats = SplatMetalView(frame: .zero)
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
        NotificationCenter.default.removeObserver(self)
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
            splats.pause()
        }
    }

    private func load() {
        do {
            let settings = try ResidenceCase.read()
            let documents = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                         appropriateFor: nil, create: false)
            let scene = documents.appendingPathComponent(settings.sceneFile)
            guard FileManager.default.isReadableFile(atPath: scene.path) else {
                report("Missing Documents/\(settings.sceneFile)")
                return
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
            splats.loadWorld(file: scene)
        } catch {
            report("Could not start Residence: \(error.localizedDescription)")
        }
    }

    func look() -> Bool {
        guard ready, running else { return false }
        splats.look(deltaYaw: .pi / 12, deltaPitch: 0)
        NSLog("Residence: Look requested (+15° yaw)")
        return true
    }

    func forward() {
        guard ready, running else { return }
        splats.walk(forward: 0.5, right: 0)
    }

    private func report(_ text: String) {
        status = text
        NSLog("Residence: %@", text)
        onStatus?()
    }

    func splatView(_ view: SplatMetalView, worldReady count: Int) {
        if let start { view.cameraPose = start }
        report("Uploaded \(count) splats")
    }

    func splatView(_ view: SplatMetalView, worldFrameReady count: Int) {
        ready = true
        view.touchLookEnabled = nativeTouchLook
        report("First Metal frame: \(count) splats, SH \(view.readStats().loadedShDegree)")
    }

    func splatView(_ view: SplatMetalView, cameraPoseChanged pose: CameraPose) {
        guard ready else { return }
        NSLog("Residence: pose x=%.3f y=%.3f z=%.3f yaw=%.3f pitch=%.3f",
              pose.x, pose.y, pose.z, pose.yaw, pose.pitch)
    }

    func splatView(_ view: SplatMetalView, worldFailed message: String) {
        ready = false
        view.touchLookEnabled = false
        report("World load failed: \(message)")
    }

    func splatView(_ view: SplatMetalView, gpuFailed message: String) {
        ready = false
        view.touchLookEnabled = false
        report("GPU failed: \(message)")
    }
}
