//
//  LeakSurvivalTests.swift
//  LeakKitTests
//
//  Proves the core contract: an object whose owner is gone but is still alive
//  gets reported; an object that actually deallocated does not (no false
//  positive).
//

import XCTest
@testable import LeakKit

private final class CaptureReporter: LeakReporting {
    private(set) var reports: [LeakReport] = []
    private let onReport: (LeakReport) -> Void
    init(onReport: @escaping (LeakReport) -> Void) { self.onReport = onReport }
    func report(_ report: LeakReport) {
        reports.append(report)
        onReport(report)
    }
    func contains(_ className: String) -> Bool {
        reports.contains { $0.className == className }
    }
}

final class LeakSurvivalTests: XCTestCase {

    override func setUp() {
        super.setUp()
        LeakKit.shared.isEnabled = true
        LeakKit.shared.clearReports()
        LeakKitConfig.survivalDelay = 0.2
    }

    override func tearDown() {
        LeakKit.shared.reporter = nil
        super.tearDown()
    }

    /// A retained object that should have died is reported as `.survived`.
    func testSurvivingObjectIsReported() {
        final class Leaky {}

        let expectation = expectation(description: "leak reported")
        let reporter = CaptureReporter { report in
            if report.className == "SurvivingTestObject" { expectation.fulfill() }
        }
        LeakKit.shared.reporter = reporter

        let leaked = Leaky()                       // held for the whole test
        LeakKit.shared.track(object: leaked, name: "SurvivingTestObject")

        wait(for: [expectation], timeout: 2.0)
        XCTAssertTrue(reporter.contains("SurvivingTestObject"))
        XCTAssertEqual(reporter.reports.first?.kind, .survived)
        withExtendedLifetime(leaked) {}            // ensure it outlives the check
    }

    /// An object that genuinely deallocates must NOT be reported.
    func testDeallocatedObjectIsNotReported() {
        let reporter = CaptureReporter { _ in }
        LeakKit.shared.reporter = reporter

        autoreleasepool {
            let transient = NSObject()
            LeakKit.shared.track(object: transient, name: "TransientTestObject")
        }                                          // transient freed here

        let settle = expectation(description: "past survival delay")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { settle.fulfill() }
        wait(for: [settle], timeout: 2.0)

        XCTAssertFalse(reporter.contains("TransientTestObject"))
    }

    /// `leakkit_willDealloc` opt-out suppresses the report.
    func testOptOutSuppressesReport() {
        final class Cached: NSObject {
            override func leakkit_willDealloc() -> Bool { false }
        }

        let reporter = CaptureReporter { _ in }
        LeakKit.shared.reporter = reporter

        let cached = Cached()
        LeakKit.shared.track(object: cached, name: "CachedTestObject")

        let settle = expectation(description: "past survival delay")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { settle.fulfill() }
        wait(for: [settle], timeout: 2.0)

        XCTAssertFalse(reporter.contains("CachedTestObject"))
        withExtendedLifetime(cached) {}
    }
}

final class MemoryFootprintTests: XCTestCase {
    /// Sanity: footprint reads a plausible non-zero value on device/sim, with
    /// a resident_size fallback if TASK_VM_INFO comes back empty.
    func testFootprintIsNonZero() {
        let snapshot = MemoryFootprint.current()
        XCTAssertGreaterThan(snapshot.phys, 0, "phys footprint should read a live value")
    }
}
