import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    private var diagnostics: FlutterMethodChannel?

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ResidenceHost") else {
            return
        }
        registrar.register(ResidenceFactory(messenger: registrar.messenger()), withId: "residence/metal")
        let channel = FlutterMethodChannel(name: "residence/diagnostics", binaryMessenger: registrar.messenger())
        diagnostics = channel
        channel.setMethodCallHandler { call, result in
            guard call.method == "record", var values = call.arguments as? [String: Any] else {
                result(FlutterMethodNotImplemented)
                return
            }
            values["resident_memory_bytes"] = ResidenceView.memoryBytes()
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("layout-checks.json")
            do {
                var history = (try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [[String: Any]] ?? []
                history.append(values)
                try JSONSerialization.data(withJSONObject: history, options: [.prettyPrinted, .sortedKeys])
                    .write(to: url, options: .atomic)
                result(values)
            } catch {
                result(FlutterError(code: "diagnostics", message: error.localizedDescription, details: nil))
            }
        }
    }
}

private final class ResidenceFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

    func create(withFrame frame: CGRect, viewIdentifier id: Int64,
                arguments args: Any?) -> FlutterPlatformView {
        ResidencePlatformView(frame: frame, id: id, messenger: messenger)
    }
}

private final class ResidencePlatformView: NSObject, FlutterPlatformView {
    private let residence: ResidenceView
    private let channel: FlutterMethodChannel

    init(frame: CGRect, id: Int64, messenger: FlutterBinaryMessenger) {
        residence = ResidenceView(frame: frame)
        channel = FlutterMethodChannel(name: "residence/view/\(id)", binaryMessenger: messenger)
        super.init()
        residence.host = "flutter"
        residence.onStatus = { [weak self] in
            guard let self else { return }
            channel.invokeMethod("status", arguments: status)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self else {
                result(FlutterMethodNotImplemented)
                return
            }
            switch call.method {
            case "status": result(status)
            case "look": result(residence.look())
            case "forward": residence.forward(); result(nil)
            case "pan":
                if let values = call.arguments as? [Double], values.count == 2 {
                    residence.look(yaw: Float(values[0]), pitch: Float(values[1]))
                }
                result(nil)
            case "run": residence.startRoute(seconds: 600); result(nil)
            case "share":
                guard FileManager.default.fileExists(atPath: residence.resultURL.path),
                      let controller = residence.window?.rootViewController else {
                    result(FlutterError(code: "no_result", message: "Complete a run first", details: nil))
                    return
                }
                let sheet = UIActivityViewController(activityItems: [residence.resultURL], applicationActivities: nil)
                sheet.popoverPresentationController?.sourceView = residence
                sheet.popoverPresentationController?.sourceRect = residence.bounds
                controller.present(sheet, animated: true)
                result(nil)
            case "snapshot": result(residence.snapshot)
            default: result(FlutterMethodNotImplemented)
            }
        }
    }

    deinit { channel.setMethodCallHandler(nil) }

    private var status: [String: Any] { residence.snapshot }

    func view() -> UIView { residence }
}
