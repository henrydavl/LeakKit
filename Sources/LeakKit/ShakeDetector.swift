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
        guard let top = LeakKitWindow.topmost() else { return }

        guard !(top is LeakHostingController) else { return }
        if let presented = top.presentedViewController, presented is LeakHostingController { return }

        AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))
        top.present(LeakHostingController(reports: LeakStore.shared.all()), animated: true)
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
