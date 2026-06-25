//
//  ShakeDetector.swift
//  LeakKit
//
//  Shake-to-reveal the inspector, app-wide, with no `motionEnded` override in
//  the host. Adapted from the same pattern used in ApiLogKit.
//

import UIKit
import AudioToolbox

final class ShakeDetector {
    static let shared = ShakeDetector()
    private init() {}

    private var installed = false

    func install() {
        guard !installed else { return }
        installed = true
        UIApplication.leakkit_swizzleSendEvent()
    }

    func handle() {
        guard LeakKit.shared.isEnabled else { return }
        DispatchQueue.main.async { self.present() }
    }

    private func present() {
        guard let rootVC = keyWindowRootVC() else { return }
        let top = topmostVC(from: rootVC)

        guard !(top is LeakHostingController) else { return }
        if let presented = top.presentedViewController, presented is LeakHostingController { return }

        AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))
        top.present(LeakHostingController(reports: LeakStore.shared.all()), animated: true)
    }

    private func keyWindowRootVC() -> UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
    }

    private func topmostVC(from root: UIViewController) -> UIViewController {
        if let presented = root.presentedViewController {
            return topmostVC(from: presented)
        }
        if let nav = root as? UINavigationController, let top = nav.topViewController {
            return topmostVC(from: top)
        }
        if let tab = root as? UITabBarController, let selected = tab.selectedViewController {
            return topmostVC(from: selected)
        }
        return root
    }
}

private extension UIApplication {
    static let swizzleSendEventOnce: Void = {
        guard
            let original = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.sendEvent(_:))),
            let replacement = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.leakkit_sendEvent(_:)))
        else { return }
        method_exchangeImplementations(original, replacement)
    }()

    static func leakkit_swizzleSendEvent() { _ = swizzleSendEventOnce }

    @objc func leakkit_sendEvent(_ event: UIEvent) {
        if event.type == .motion, event.subtype == .motionShake {
            ShakeDetector.shared.handle()
        }
        leakkit_sendEvent(event)
    }
}
