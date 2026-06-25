//
//  UIViewController+Tracking.swift
//  LeakKit
//
//  Swizzles VC lifecycle so every screen is watched automatically — no per-VC
//  code in the host app. `UIHostingController` is a `UIViewController`, so
//  SwiftUI screens are covered by the same hook.
//

import UIKit

extension UIViewController {

    static let leakkit_installSwizzles: Void = {
        swizzle(#selector(viewDidAppear(_:)), #selector(leakkit_viewDidAppear(_:)))
        swizzle(#selector(viewDidDisappear(_:)), #selector(leakkit_viewDidDisappear(_:)))
    }()

    static func leakkit_install() { _ = leakkit_installSwizzles }

    private static func swizzle(_ original: Selector, _ replacement: Selector) {
        guard
            let originalMethod = class_getInstanceMethod(UIViewController.self, original),
            let replacementMethod = class_getInstanceMethod(UIViewController.self, replacement)
        else { return }
        method_exchangeImplementations(originalMethod, replacementMethod)
    }

    // MARK: - Swizzled implementations (names are the *original* impls post-swap)

    @objc func leakkit_viewDidAppear(_ animated: Bool) {
        leakkit_viewDidAppear(animated)            // calls the real viewDidAppear
        MemorySampler.shared.noteAppear(self)
    }

    @objc func leakkit_viewDidDisappear(_ animated: Bool) {
        leakkit_viewDidDisappear(animated)         // calls the real viewDidDisappear
        guard LeakKit.shared.isEnabled, leakkit_isLeaving else { return }

        let path = leakkit_screenPath()
        var boxes: [WeakBox] = [WeakBox(self, screenPath: path)]
        for child in children {
            boxes.append(WeakBox(child, screenPath: path + [WeakBox.className(of: child)]))
        }
        if LeakKitConfig.trackViewSubviews, isViewLoaded {
            boxes.append(contentsOf: view.leakkit_subtreeBoxes(screenPath: path))
        }

        LeakTracker.shared.watch(boxes)
        MemorySampler.shared.noteClose(self, screenPath: path)
    }

    // MARK: - Helpers

    /// `true` when this VC is actually going away (popped or dismissed), not
    /// merely covered by a pushed/presented screen.
    private var leakkit_isLeaving: Bool {
        isMovingFromParent || isBeingDismissed
    }

    /// Navigation breadcrumb (outermost → this screen), bounded so a pathological
    /// hierarchy can't loop.
    func leakkit_screenPath() -> [String] {
        var names: [String] = []
        var current: UIViewController? = self
        var guardCount = 0
        while let viewController = current, guardCount < 16 {
            names.insert(WeakBox.className(of: viewController), at: 0)
            current = viewController.parent ?? viewController.presentingViewController
            guardCount += 1
        }
        return names
    }
}
