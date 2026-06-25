//
//  LeakReporting.swift
//  LeakKit
//
//  Plug point for shipping findings off-device. This is the piece Xcode can't
//  give you: leaks from any TestFlight device flow back through here.
//

import Foundation

/// Conform your own analytics (Firebase, AppsFlyer, a custom backend, …) to
/// receive every finding, or use the bundled `URLSessionLeakReporter`.
///
/// Calls may arrive on a background queue. Implementations should be cheap and
/// non-blocking.
public protocol LeakReporting: AnyObject {
    func report(_ report: LeakReport)
}
