//
//  LeakListViewModel.swift
//  LeakKit
//

import SwiftUI

final class LeakListViewModel: ObservableObject {

    @Published var reports: [LeakReport]
    @Published var searchText: String = ""
    @Published var shareItem: ShareItem?

    /// Live memory snapshot shown in the header.
    let footprint: MemoryFootprint.Snapshot

    init(reports: [LeakReport]) {
        self.reports = reports
        self.footprint = LeakStore.shared.snapshot()
    }

    var filtered: [LeakReport] {
        guard !searchText.isEmpty else { return reports }
        let needle = searchText.lowercased()
        return reports.filter {
            $0.className.lowercased().contains(needle)
                || $0.screenPath.joined(separator: "/").lowercased().contains(needle)
        }
    }

    var survivedCount: Int { reports.filter { $0.kind == .survived }.count }
    var growthCount: Int { reports.filter { $0.kind == .footprintGrowth }.count }

    func clear() {
        LeakKit.shared.clearReports()
        reports = []
    }

    func exportAll() {
        shareItem = ShareItem(text: LeakExporter.text(for: reports))
    }
}
