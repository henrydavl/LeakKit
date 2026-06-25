//
//  URLSessionLeakReporter.swift
//  LeakKit
//
//  Default remote reporter: batches findings and POSTs JSON to an endpoint you
//  control. Privacy: only class names + numeric memory + device/build metadata
//  are sent — never user data.
//

import Foundation
import UIKit

public final class URLSessionLeakReporter: LeakReporting {

    /// Device + build envelope attached to every batch.
    struct DeviceInfo: Codable {
        let model: String
        let systemName: String
        let systemVersion: String
        let appVersion: String
        let appBuild: String
        let bundleIdentifier: String
        let isTestFlight: Bool
    }

    struct Batch: Codable {
        let device: DeviceInfo
        let reports: [LeakReport]
        let sentAt: Date
    }

    private let endpoint: URL
    private let session: URLSession
    private let batchSize: Int
    private let flushInterval: TimeInterval

    private let queue = DispatchQueue(label: "leakkit.reporter.queue")
    private var buffer: [LeakReport] = []
    private var flushTimer: DispatchSourceTimer?

    /// - Parameters:
    ///   - endpoint: where batches are POSTed.
    ///   - batchSize: flush once this many reports accumulate (default 10).
    ///   - flushInterval: also flush on this cadence so stragglers ship (default 30s).
    public init(
        endpoint: URL,
        session: URLSession = .shared,
        batchSize: Int = 10,
        flushInterval: TimeInterval = 30
    ) {
        self.endpoint = endpoint
        self.session = session
        self.batchSize = max(1, batchSize)
        self.flushInterval = flushInterval
        startTimer()
    }

    deinit { flushTimer?.cancel() }

    public func report(_ report: LeakReport) {
        guard LeakKit.shared.isEnabled else { return }
        queue.async {
            self.buffer.append(report)
            if self.buffer.count >= self.batchSize { self.flushLocked() }
        }
    }

    /// Force-send anything buffered (e.g. on app background).
    public func flush() {
        queue.async { self.flushLocked() }
    }

    // MARK: - Internals

    private func startTimer() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + flushInterval, repeating: flushInterval)
        timer.setEventHandler { [weak self] in self?.flushLocked() }
        timer.resume()
        flushTimer = timer
    }

    /// Must be called on `queue`.
    private func flushLocked() {
        guard !buffer.isEmpty else { return }
        let batch = Batch(device: Self.deviceInfo(), reports: buffer, sentAt: Date())
        buffer.removeAll()

        guard let body = try? JSONEncoder.leakkit.encode(batch) else { return }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        session.dataTask(with: request) { [weak self] _, response, error in
            // Best-effort: on failure, requeue so a later flush retries.
            let failed = error != nil
                || (response as? HTTPURLResponse).map { !(200..<300).contains($0.statusCode) } ?? false
            if failed {
                self?.queue.async { self?.buffer.insert(contentsOf: batch.reports, at: 0) }
            }
        }.resume()
    }

    private static func deviceInfo() -> DeviceInfo {
        let info = Bundle.main.infoDictionary
        return DeviceInfo(
            model: hardwareModel(),
            systemName: UIDevice.current.systemName,
            systemVersion: UIDevice.current.systemVersion,
            appVersion: info?["CFBundleShortVersionString"] as? String ?? "—",
            appBuild: info?["CFBundleVersion"] as? String ?? "—",
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "—",
            isTestFlight: Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        )
    }

    private static func hardwareModel() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce(into: "") { result, element in
            if let value = element.value as? Int8, value != 0 {
                result.append(Character(UnicodeScalar(UInt8(value))))
            }
        }
        return identifier
    }
}

extension JSONEncoder {
    static let leakkit: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}
