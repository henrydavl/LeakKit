# LeakKit

A **LeakCanary-style, runtime memory-leak detector for iOS** that ships inside your binary and reports from **any** device — including TestFlight testers you can't attach Xcode to.

Xcode's leak tools only work on a tethered, registered device. LeakKit works wherever your build runs, surfaces findings in-app (shake to open), and ships them off-device through a reporter you control.

> Requires iOS 15+. Swift Package. UIKit-first (SwiftUI screens hosted in `UIHostingController` are covered automatically; track view-models explicitly).

## What it detects

- **Survived objects** — after a screen is popped/dismissed, LeakKit keeps a weak handle and, `survivalDelay` seconds later, checks whether it's still alive. If it is, that's the signature of a retain cycle. (This is the LeakCanary "watch a reference, wait, see if it's still reachable" idea, adapted to ARC.)
- **Footprint growth** — captures the process `phys_footprint` when a screen appears and again after it closes and settles. If memory doesn't come back down, it's reported — catching leaks no single object check would (image-decode buffers, `WKWebView` warmup, SDK caches).

## Install

Add the package, then `import LeakKit`.

```swift
.package(path: "../LeakKit")          // or your Git URL
```

## Quick start

Enable it for internal builds only and start it once at launch:

```swift
import LeakKit

// TestFlight builds carry a "sandboxReceipt"; App Store builds do not.
let isTestFlight = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"

LeakKit.shared.isEnabled = isTestFlight                 // or `isTestFlight || isDebug`
LeakKit.shared.reporter  = URLSessionLeakReporter(endpoint: yourEndpoint)
LeakKit.shared.start()                                  // installs swizzles + memory sampler
LeakKit.shared.enableShakeToOpen()                      // shake → in-app inspector
```

> ⚠️ **TestFlight gating is the whole point.** TestFlight ships a **Release** build, so `#if DEBUG` would strip LeakKit there. Gate on the `sandboxReceipt` check above so it runs on TestFlight but stays silent for App Store users.

### SwiftUI / non-UIViewController types

SwiftUI `View`s are value types with no `deinit`; the real leak risk is the reference types they own. Watch those explicitly:

```swift
final class LoginViewModel: ObservableObject {
    init() { LeakKit.shared.track(object: self, name: "LoginViewModel") }
}
```

## Surfacing findings

- **In-app:** shake the device (or `LeakKit.shared.presentInspector(from:)`) for a SwiftUI list of findings + current memory, with per-finding detail and share/export.
- **Remote:** `URLSessionLeakReporter` batches findings and POSTs JSON to your endpoint. Conform your own analytics to `LeakReporting` to route them elsewhere.
- **Immediate hook:** `LeakKit.shared.onLeak = { report in ... }` fires on the main queue for every finding.

**Privacy:** reports contain only class names, screen path (class names), numeric memory, and device/build metadata — never user data.

## Tuning

```swift
LeakKitConfig.survivalDelay = 3.0                       // wait before declaring a leak
LeakKitConfig.sampleInterval = 2.0                      // footprint sampler cadence
LeakKitConfig.footprintGrowthThresholdBytes = 20 * 1024 * 1024
LeakKitConfig.trackViewSubviews = false                 // also watch the view subtree (noisier)
LeakKitConfig.ignoredClasses.insert("MyCachedViewController")
```

Opt a single class out of survival checks:

```swift
final class CachedMapViewController: UIViewController {
    override func leakkit_willDealloc() -> Bool { false }   // "I'm intentionally retained"
}
```

## Why this helps the "500 MB on first login, 100 MB on reopen" case

On reopen the user is already authenticated, so the heavy login/onboarding code path never runs — you're comparing two different paths, not the same one before/after. Point LeakKit at the first-install login flow and read off:

- Are any login view controllers / view-models flagged as **survived**? → a real retain cycle.
- Does the footprint **come back down** after login succeeds, or does it report **growth**? → if it never recedes and nothing is flagged, it's first-run cost (image decode / webview / caches), not a leak.

## Tests

```bash
xcodebuild test -scheme LeakKit -destination 'generic/platform=iOS Simulator'
```

Covers: a retained object is reported, a deallocated one is not (no false positive), the `leakkit_willDealloc` opt-out, and footprint reads.
