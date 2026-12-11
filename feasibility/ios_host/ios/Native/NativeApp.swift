import UIKit

@main
final class NativeApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = NativeScene.self
        return configuration
    }
}

final class NativeScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = NativeController()
        self.window = window
        window.makeKeyAndVisible()
    }
}

final class NativeController: UIViewController {
    override func loadView() {
        let residence = ResidenceView(frame: .zero)
        residence.nativeTouchLook = true
        let status = UILabel()
        status.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        status.textColor = .white
        status.numberOfLines = 0
        let look = UIButton(type: .system)
        look.configuration = .filled()
        look.setTitle("Look +15°", for: .normal)
        look.addAction(UIAction { [weak residence] _ in _ = residence?.look() }, for: .touchUpInside)
        let forward = UIButton(type: .system)
        forward.configuration = .filled()
        forward.setTitle("Forward 0.5 m", for: .normal)
        forward.addAction(UIAction { [weak residence] _ in residence?.forward() }, for: .touchUpInside)
        look.isEnabled = false
        forward.isEnabled = false
        status.text = residence.status
        residence.onStatus = { [weak residence] in
            guard let residence else { return }
            status.text = residence.status
            look.isEnabled = residence.ready
            forward.isEnabled = residence.ready
        }

        let buttons = UIStackView(arrangedSubviews: [look, forward])
        buttons.spacing = 8
        let controls = UIStackView(arrangedSubviews: [status, buttons])
        controls.axis = .vertical
        controls.spacing = 8
        controls.translatesAutoresizingMaskIntoConstraints = false
        residence.addSubview(controls)
        let safe = residence.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            controls.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            controls.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -16),
            controls.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
        ])
        view = residence
    }
}
