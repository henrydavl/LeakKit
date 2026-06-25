//
//  NSObject+WillDealloc.swift
//  LeakKit
//
//  Opt-out hook. The survival checker asks each watched object whether it is
//  *expected* to deallocate soon. Objects that are legitimately retained
//  (caches, singletons, pooled controllers) override this to return `false`.
//

import Foundation

public extension NSObject {

    /// Return `false` to tell LeakKit "I'm intentionally kept alive — don't
    /// flag me." Default is `true` (do check me).
    ///
    ///     final class CachedMapViewController: UIViewController {
    ///         override func leakkit_willDealloc() -> Bool { false }
    ///     }
    @objc func leakkit_willDealloc() -> Bool {
        !LeakKitConfig.ignoredClasses.contains(String(describing: type(of: self)))
    }
}
