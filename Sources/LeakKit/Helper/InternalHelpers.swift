//
//  InternalHelpers.swift
//  LeakKit
//
//  Vendored utilities, kept `internal` so they never collide with the host
//  app's own extensions.
//

import Foundation

enum ByteFormat {
    private static let formatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        formatter.allowedUnits = [.useMB, .useGB, .useKB]
        return formatter
    }()

    static func string(_ bytes: UInt64) -> String {
        formatter.string(fromByteCount: Int64(bytes))
    }

    static func string(_ bytes: Int64) -> String {
        let sign = bytes < 0 ? "-" : ""
        return sign + formatter.string(fromByteCount: abs(bytes))
    }
}

extension Date {
    /// Row-timestamp format used across the inspector
    /// (e.g. "Wednesday, 10 June 2026, 13:56:02").
    func leakkitFormatted() -> String {
        let formatter = DateFormatter()
        formatter.locale = LeakKitConfig.dateLocale
        formatter.dateFormat = "EEEE, dd MMMM yyyy, HH:mm:ss"
        return formatter.string(from: self)
    }
}
