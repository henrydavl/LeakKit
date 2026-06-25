//
//  MemorySampler.swift
//  LeakKit
//
//  Periodically records the process footprint, and — the part that answers
//  "does memory come back down after a screen closes?" — captures a per-screen
//  baseline on appear and re-checks after the screen tears down and settles.
//

import Foundation
import UIKit

final class MemorySampler {

    static let shared = MemorySampler()
    private init() {}

    private var timer: Timer?
    private var started = false

    /// Footprint captured the first time each screen appeared, keyed by the
    /// screen's identity. Compared against post-teardown footprint.
    private var appearBaselines: [ObjectIdentifier: UInt64] = [:]

    // MARK: - Lifecycle

    func start() {
        guard !started, LeakKit.shared.isEnabled else { return }
        started = true
        // Timer must be scheduled on the main run loop.
        let interval = LeakKitConfig.sampleInterval
        DispatchQueue.main.async {
            self.timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
                LeakStore.shared.recordSample(MemoryFootprint.current())
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        started = false
    }

    // MARK: - Per-screen tracking (called from the VC swizzle)

    /// Record the footprint baseline for a screen the first time it appears.
    func noteAppear(_ viewController: UIViewController) {
        guard LeakKit.shared.isEnabled else { return }
        let key = ObjectIdentifier(viewController)
        if appearBaselines[key] == nil {
            appearBaselines[key] = MemoryFootprint.physFootprint()
        }
    }

    /// A screen is being torn down. After it settles, compare footprint to its
    /// appear-time baseline; if memory didn't come back, emit `.footprintGrowth`.
    func noteClose(_ viewController: UIViewController, screenPath: [String]) {
        guard LeakKit.shared.isEnabled else { return }
        let key = ObjectIdentifier(viewController)
        guard let baseline = appearBaselines[key] else { return }
        appearBaselines.removeValue(forKey: key)

        let className = WeakBox.className(of: viewController)
        // Wait past the survival delay so dealloc + autorelease pools drain.
        DispatchQueue.main.asyncAfter(deadline: .now() + LeakKitConfig.survivalDelay + 0.5) {
            let now = MemoryFootprint.current()
            let delta = Int64(now.phys) - Int64(baseline)
            guard delta > Int64(LeakKitConfig.footprintGrowthThresholdBytes) else { return }

            let report = LeakReport(
                kind: .footprintGrowth,
                className: className,
                screenPath: screenPath,
                footprintBytes: now.phys,
                availableBytes: now.available,
                deltaBytes: delta,
                detail: "Footprint stayed \(ByteFormat.string(UInt64(delta))) above this screen's baseline after it closed."
            )
            LeakKit.shared.emit(report)
        }
    }
}
