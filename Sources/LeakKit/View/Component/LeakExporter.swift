//
//  LeakExporter.swift
//  LeakKit
//

import Foundation

enum LeakExporter {

    /// Human-readable dump of a single finding.
    static func text(for report: LeakReport) -> String {
        var output = "[\(report.kind.title)] \(report.className)\n"
        output += "Time: \(report.timestamp.leakkitFormatted())\n"
        output += "Screen: \(report.screenPath.joined(separator: " › "))\n"
        output += "Footprint: \(ByteFormat.string(report.footprintBytes))\n"
        output += "Available before jetsam: \(ByteFormat.string(report.availableBytes))\n"
        if let delta = report.deltaBytes {
            output += "Residual vs baseline: \(ByteFormat.string(delta))\n"
        }
        if let detail = report.detail {
            output += "Note: \(detail)\n"
        }
        return output
    }

    /// Dump of all findings, newest first.
    static func text(for reports: [LeakReport]) -> String {
        guard !reports.isEmpty else { return "No leaks recorded." }
        let body = reports.map { text(for: $0) }.joined(separator: "\n----------------------------------------\n")
        return "LeakKit report — \(reports.count) finding(s)\n\n" + body
    }
}
