//
//  LeakListView.swift
//  LeakKit
//

import SwiftUI

public struct LeakListView: View {

    @StateObject private var viewModel: LeakListViewModel
    private let onClose: () -> Void
    /// When `true`, the view assumes it's pushed into a host navigation stack
    /// (e.g. ApiLogKit's Developer Options) and omits its own `NavigationView`
    /// and Close button to avoid nested nav bars.
    private let embedded: Bool

    init(reports: [LeakReport], embedded: Bool = false, onClose: @escaping () -> Void) {
        _viewModel = StateObject(wrappedValue: LeakListViewModel(reports: reports))
        self.embedded = embedded
        self.onClose = onClose
    }

    public var body: some View {
        if embedded {
            list
        } else {
            NavigationView { list }
                .navigationViewStyle(.stack)
        }
    }

    private var list: some View {
        List {
            Section { memoryHeader }

            if viewModel.filtered.isEmpty {
                Section { emptyState }
            } else {
                Section("Findings (\(viewModel.filtered.count))") {
                    ForEach(viewModel.filtered) { report in
                        NavigationLink {
                            LeakDetailView(report: report)
                        } label: {
                            LeakRowView(report: report)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $viewModel.searchText, prompt: "Filter by class or screen")
        .navigationTitle("LeakKit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // Empty when embedded — the host nav provides a back button.
                if !embedded {
                    Button("Close", action: onClose)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        viewModel.exportAll()
                    } label: {
                        Label("Export all", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) {
                        viewModel.clear()
                    } label: {
                        Label("Clear", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $viewModel.shareItem) { item in
            ShareSheet(text: item.text)
        }
    }

    private var memoryHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Memory", systemImage: "memorychip")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
            HStack {
                metric("Footprint", ByteFormat.string(viewModel.footprint.phys))
                Spacer()
                metric("Headroom", ByteFormat.string(viewModel.footprint.available))
            }
            HStack(spacing: 16) {
                tag("\(viewModel.survivedCount) leaked", color: .red)
                tag("\(viewModel.growthCount) not freed", color: .orange)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 4)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundColor(.secondary)
            Text(value).font(.headline.monospacedDigit())
        }
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .clipShape(Capsule())
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.seal")
                .font(.largeTitle)
                .foregroundColor(.green)
            Text("No leaks recorded")
                .font(.headline)
            Text("Navigate around the app, then come back. Closed screens that stay alive show up here.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

struct LeakRowView: View {
    let report: LeakReport

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: report.kind == .survived ? "arrow.triangle.2.circlepath" : "chart.line.uptrend.xyaxis")
                .foregroundColor(report.kind == .survived ? .red : .orange)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(report.className)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(report.screenPath.joined(separator: " › "))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if let delta = report.deltaBytes {
                Text("+\(ByteFormat.string(delta))")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}
