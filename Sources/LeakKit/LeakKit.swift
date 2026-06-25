//
//  LeakKit.swift
//  LeakKit
//
//  A LeakCanary-style, runtime leak detector for iOS that ships in your binary
//  and reports from any device — including TestFlight testers you can't attach
//  Xcode to.
//
//  Quick start (dev / TestFlight builds only):
//
//      let isTestFlight = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
//      LeakKit.shared.isEnabled = isTestFlight            // off in App Store builds
//      LeakKit.shared.reporter  = URLSessionLeakReporter(endpoint: myEndpoint)
//      LeakKit.shared.start()                             // swizzles + memory sampler
//      LeakKit.shared.enableShakeToOpen()                 // shake → inspector
//
//  For SwiftUI / non-VC reference types (view-models, services):
//
//      LeakKit.shared.track(object: loginViewModel, name: "LoginViewModel")
//

import UIKit
import SwiftUI

public final class LeakKit {

    public static let shared = LeakKit()
    private init() {}

    /// Master switch. Gate this on your environment — typically `#if DEBUG` or a
    /// TestFlight check — so the detector never runs for App Store users.
    public var isEnabled: Bool = true

    /// Where findings are shipped off-device. Set to a `URLSessionLeakReporter`
    /// or your own analytics conforming to `LeakReporting`. Retained.
    public var reporter: LeakReporting?

    /// Called on the main queue for every finding — wire up a badge, banner, or
    /// `os_log` here if you want immediate in-app signal.
    public var onLeak: ((LeakReport) -> Void)?

    private var started = false

    // MARK: - Setup

    /// Installs the lifecycle swizzles and starts the memory sampler. Call once
    /// at startup (after setting `isEnabled`). No-op when disabled.
    public func start() {
        guard isEnabled, !started else { return }
        started = true
        UIViewController.leakkit_install()
        MemorySampler.shared.start()
    }

    /// Adds a global shake gesture that presents the inspector from any screen.
    public func enableShakeToOpen() {
        ShakeDetector.shared.install()
    }

    // MARK: - Manual tracking

    /// Watch any reference type that should soon deallocate (a view-model on
    /// teardown, a service after logout). If it's still alive after
    /// `LeakKitConfig.survivalDelay`, it's reported.
    public func track(object: AnyObject, name: String? = nil) {
        guard isEnabled else { return }
        let label = name ?? WeakBox.className(of: object)
        LeakTracker.shared.watch([WeakBox(object, name: name, screenPath: [label])])
    }

    // MARK: - Reading findings

    /// All findings currently buffered (newest first).
    public func reports() -> [LeakReport] { LeakStore.shared.all() }

    /// Latest memory snapshot (phys footprint + available headroom).
    public func currentFootprint() -> (phys: UInt64, available: UInt64) {
        let snapshot = MemoryFootprint.current()
        return (snapshot.phys, snapshot.available)
    }

    /// Clears stored findings and lets previously-reported screens be flagged
    /// again (useful after a fix attempt).
    public func clearReports() {
        LeakStore.shared.clear()
        LeakTracker.shared.resetDedupe()
    }

    /// Present the inspector from the front-most controller — no presenter or
    /// view-hierarchy walking needed by the caller:
    ///
    ///     Button("Memory Leaks") { LeakKit.shared.presentInspector() }
    @discardableResult
    public func presentInspector() -> Bool {
        guard isEnabled, let presenter = LeakKitWindow.topmost() else { return false }
        // Don't stack a second inspector on top of one already showing.
        if presenter is LeakHostingController { return false }
        if presenter.presentedViewController is LeakHostingController { return false }
        return presentInspector(from: presenter)
    }

    /// Present the inspector from a specific presenter (use when you already
    /// have the right controller, e.g. a UIKit debug screen).
    @discardableResult
    public func presentInspector(from presenter: UIViewController) -> Bool {
        guard isEnabled else { return false }
        presenter.present(LeakHostingController(reports: LeakStore.shared.all()), animated: true)
        return true
    }

    /// An embeddable SwiftUI inspector for plugging into a host's existing debug
    /// menu — e.g. ApiLogKit's `developerOptionsProvider`, so a single shake
    /// opens ApiLogKit and a row pushes LeakKit (no second shake to conflict):
    ///
    ///     ApiLogKitConfig.developerOptionsProvider = { onDismiss in
    ///         LeakKit.shared.makeInspectorView(onDismiss: onDismiss)
    ///     }
    ///
    /// Omits its own navigation chrome since the host provides it.
    public func makeInspectorView(onDismiss: @escaping () -> Void) -> AnyView {
        AnyView(LeakListView(reports: LeakStore.shared.all(), embedded: true, onClose: onDismiss))
    }

    /// A self-contained SwiftUI inspector with its OWN navigation bar and a
    /// Close button — for presenting modally (`.sheet` / `.baseSheet`) where no
    /// host navigation stack is available. `onClose` should dismiss the sheet.
    ///
    ///     .sheet(isPresented: $show) {
    ///         LeakKit.shared.makeStandaloneInspectorView(onClose: { show = false })
    ///     }
    public func makeStandaloneInspectorView(onClose: @escaping () -> Void) -> AnyView {
        AnyView(LeakListView(reports: LeakStore.shared.all(), embedded: false, onClose: onClose))
    }

    // MARK: - Internal plumbing

    func emit(_ report: LeakReport) {
        LeakStore.shared.add(report)
        reporter?.report(report)
        DispatchQueue.main.async { self.onLeak?(report) }
    }
}
