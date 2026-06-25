//
//  LeakDetailView.swift
//  LeakKit
//

import SwiftUI

struct LeakDetailView: View {

    let report: LeakReport
    @State private var shareItem: ShareItem?

    var body: some View {
        List {
            Section {
                row("Kind", report.kind.title)
                row("Class", report.className)
                row("When", report.timestamp.leakkitFormatted())
            }

            Section("Screen path") {
                ForEach(Array(report.screenPath.enumerated()), id: \.offset) { index, name in
                    HStack {
                        Text(String(repeating: "   ", count: index) + (index == 0 ? "" : "› ") + name)
                            .font(.callout.monospaced())
                        Spacer()
                    }
                }
            }

            Section("Memory") {
                row("Footprint", ByteFormat.string(report.footprintBytes))
                row("Headroom before jetsam", ByteFormat.string(report.availableBytes))
                if let delta = report.deltaBytes {
                    row("Residual vs baseline", ByteFormat.string(delta))
                }
            }

            if let detail = report.detail {
                Section("Note") {
                    Text(detail).font(.callout)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(report.className)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    shareItem = ShareItem(text: LeakExporter.text(for: report))
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(text: item.text)
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundColor(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.callout)
    }
}
