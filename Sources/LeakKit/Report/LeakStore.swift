//
//  LeakStore.swift
//  LeakKit
//
//  In-memory ring buffer of findings + the latest memory snapshot. Drives the
//  in-app inspector and is the source the reporter reads from. Thread-safe.
//

import Foundation

final class LeakStore {

    static let shared = LeakStore()
    private init() {}

    private let queue = DispatchQueue(label: "leakkit.store.queue")
    private var reports: [LeakReport] = []                 // newest first
    private var latestSnapshot: MemoryFootprint.Snapshot?

    func add(_ report: LeakReport) {
        queue.async {
            self.reports.insert(report, at: 0)
            if self.reports.count > LeakKitConfig.maxStoredReports {
                self.reports.removeLast(self.reports.count - LeakKitConfig.maxStoredReports)
            }
        }
    }

    func all() -> [LeakReport] {
        queue.sync { reports }
    }

    func clear() {
        queue.async { self.reports.removeAll() }
    }

    func recordSample(_ snapshot: MemoryFootprint.Snapshot) {
        queue.async { self.latestSnapshot = snapshot }
    }

    func snapshot() -> MemoryFootprint.Snapshot {
        queue.sync { latestSnapshot } ?? MemoryFootprint.current()
    }
}
