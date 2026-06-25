//
//  TopmostViewController.swift
//  LeakKit
//
//  Shared key-window / front-most-controller resolution, used by both the shake
//  gesture and `LeakKit.presentInspector()` so consumers never have to walk the
//  controller hierarchy themselves.
//

import UIKit

enum LeakKitWindow {

    static func keyWindowRootViewController() -> UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
    }

    /// The front-most presented controller, walking through presentations,
    /// navigation stacks, and tab selections.
    static func topmost(from root: UIViewController? = LeakKitWindow.keyWindowRootViewController()) -> UIViewController? {
        guard let root else { return nil }
        if let presented = root.presentedViewController {
            return topmost(from: presented)
        }
        if let nav = root as? UINavigationController, let top = nav.topViewController {
            return topmost(from: top)
        }
        if let tab = root as? UITabBarController, let selected = tab.selectedViewController {
            return topmost(from: selected)
        }
        return root
    }
}
