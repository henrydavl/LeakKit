//
//  LeakReport.swift
//  LeakKit
//

import Foundation

/// A single finding produced by LeakKit.
///
/// Two kinds:
/// - `.survived` — a reference-type that should have deallocated (its screen
///   closed) is still alive after `LeakKitConfig.survivalDelay`. The likely
///   sign of a retain cycle.
/// - `.footprintGrowth` — after a screen closed and memory settled, the
///   process footprint did not return near its pre-screen baseline. Catches
///   leaks that no single object check would (caches, image decode buffers,
///   webview warmup that never frees).
public struct LeakReport: Codable, Identifiable, Equatable {

    public enum Kind: String, Codable {
        case survived
        case footprintGrowth
    }

    public let id: UUID
    public let kind: Kind

    /// For `.survived`: the leaked class name. For `.footprintGrowth`: the
    /// screen whose teardown didn't free memory.
    public let className: String

    /// Navigation breadcrumb at the time of the report (outermost → innermost).
    public let screenPath: [String]

    /// `phys_footprint` (bytes) at the moment the report was emitted.
    public let footprintBytes: UInt64

    /// Bytes still available before this process is jetsammed
    /// (`os_proc_available_memory`).
    public let availableBytes: UInt64

    /// For `.footprintGrowth`: residual bytes still held vs. the screen's
    /// pre-appear baseline. `nil` for `.survived`.
    public let deltaBytes: Int64?

    public let timestamp: Date

    /// Freeform human-readable note.
    public let detail: String?

    public init(
        id: UUID = UUID(),
        kind: Kind,
        className: String,
        screenPath: [String],
        footprintBytes: UInt64,
        availableBytes: UInt64,
        deltaBytes: Int64? = nil,
        timestamp: Date = Date(),
        detail: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.className = className
        self.screenPath = screenPath
        self.footprintBytes = footprintBytes
        self.availableBytes = availableBytes
        self.deltaBytes = deltaBytes
        self.timestamp = timestamp
        self.detail = detail
    }
}

public extension LeakReport.Kind {
    var title: String {
        switch self {
        case .survived: return "Leaked object"
        case .footprintGrowth: return "Memory not freed"
        }
    }
}
