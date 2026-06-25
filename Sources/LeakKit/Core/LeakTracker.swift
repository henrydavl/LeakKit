//
//  LeakTracker.swift
//  LeakKit
//
//  The survival check — LeakKit's analog of LeakCanary's ObjectWatcher. ARC has
//  no GC to force, so instead we keep a weak handle to an object whose owner is
//  gone, wait, and see if it's still alive.
//

import Foundation

final class LeakTracker {

    static let shared = LeakTracker()
    private init() {}

    private let queue = DispatchQueue(label: "leakkit.tracker.queue")
    /// Dedupe key = className + screenPath, so a chronically leaking screen is
    /// reported once rather than on every visit.
    private var reportedKeys = Set<String>()

    /// Watch a set of objects that should deallocate. After
    /// `LeakKitConfig.survivalDelay`, any that are still alive (and haven't
    /// opted out via `leakkit_willDealloc`) are reported.
    func watch(_ boxes: [WeakBox], delay: TimeInterval = LeakKitConfig.survivalDelay) {
        guard LeakKit.shared.isEnabled, !boxes.isEmpty else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.evaluate(boxes)
        }
    }

    private func evaluate(_ boxes: [WeakBox]) {
        for box in boxes {
            guard let object = box.object else { continue }          // freed → healthy
            if LeakKitConfig.ignoredClasses.contains(box.className) { continue }
            // Opt-out hook: object can declare it's legitimately retained.
            if let nsObject = object as? NSObject, !nsObject.leakkit_willDealloc() { continue }
            emitIfNew(box)
        }
    }

    private func emitIfNew(_ box: WeakBox) {
        let key = box.className + "|" + box.screenPath.joined(separator: "/")
        let isNew: Bool = queue.sync {
            guard !reportedKeys.contains(key) else { return false }
            reportedKeys.insert(key)
            return true
        }
        guard isNew else { return }

        let snapshot = MemoryFootprint.current()
        let seconds = Int(LeakKitConfig.survivalDelay.rounded())
        let report = LeakReport(
            kind: .survived,
            className: box.className,
            screenPath: box.screenPath,
            footprintBytes: snapshot.phys,
            availableBytes: snapshot.available,
            detail: "\(box.className) was still alive \(seconds)s after its screen closed — likely a retain cycle."
        )
        LeakKit.shared.emit(report)
    }

    /// Allows a previously-reported screen to be flagged again (e.g. after a fix
    /// attempt). Exposed via `LeakKit.shared.clearReports()`.
    func resetDedupe() {
        queue.async { self.reportedKeys.removeAll() }
    }
}
