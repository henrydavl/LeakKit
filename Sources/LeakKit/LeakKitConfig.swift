//
//  LeakKitConfig.swift
//  LeakKit
//
//  Host-app tuning knobs. Everything has a sensible default; the library works
//  out of the box.
//

import Foundation

public enum LeakKitConfig {

    /// How long after a screen closes to wait before declaring a still-alive
    /// object a leak. Long enough for dealloc + autorelease pools to drain.
    public static var survivalDelay: TimeInterval = 3.0

    /// Cadence of the background footprint sampler.
    public static var sampleInterval: TimeInterval = 2.0

    /// A closed screen whose footprint stays this many bytes above its
    /// appear-time baseline is reported as `.footprintGrowth`. Default 20 MB.
    public static var footprintGrowthThresholdBytes: UInt64 = 20 * 1024 * 1024

    /// When `true`, the VC's view subtree is also watched for survival. Off by
    /// default — recycled cells / system views make subview tracking noisy.
    public static var trackViewSubviews: Bool = false

    /// Max findings retained in memory (drives the inspector / ring buffer).
    public static var maxStoredReports: Int = 200

    /// Locale used when formatting timestamps in the inspector.
    public static var dateLocale: Locale = .current

    /// Class names never flagged. Seeded with transient system controllers that
    /// legitimately outlive their presenting screen. Add your own cached screens.
    public static var ignoredClasses: Set<String> = [
        "UIInputWindowController",
        "UICompatibilityInputViewController",
        "UISystemKeyboardDockController",
        "UIPredictionViewController",
        "UIKeyboardCandidateGridCollectionViewController",
        "_UIAlertControllerTextFieldViewController",
        "UISystemInputAssistantViewController",
        "_UIRemoteInputViewController",
    ]
}
