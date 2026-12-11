import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ResidenceHost") else {
            return
        }
        registrar.register(ResidenceFactory(messenger: registrar.messenger()), withId: "residence/metal")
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
            default: result(FlutterMethodNotImplemented)
            }
        }
    }

    deinit { channel.setMethodCallHandler(nil) }

    private var status: [String: Any] { ["text": residence.status, "ready": residence.ready] }

    func view() -> UIView { residence }
}
