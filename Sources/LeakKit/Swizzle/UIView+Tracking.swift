//
//  UIView+Tracking.swift
//  LeakKit
//
//  Optional: when `LeakKitConfig.trackViewSubviews` is on, a closing screen's
//  view subtree is also watched. Off by default — recycled cells and system
//  views make this noisy — but useful when hunting a view-level retain cycle.
//

import UIKit

extension UIView {

    /// Flatten the receiver's subtree into watch boxes. Skips classes that are
    /// expected to be reused/retained by the system.
    func leakkit_subtreeBoxes(screenPath: [String]) -> [WeakBox] {
        var boxes: [WeakBox] = []
        leakkit_walk(into: &boxes, screenPath: screenPath, depth: 0)
        return boxes
    }

    private func leakkit_walk(into boxes: inout [WeakBox], screenPath: [String], depth: Int) {
        guard depth < 64 else { return }
        let name = WeakBox.className(of: self)
        if !Self.leakkit_skippedPrefixes.contains(where: name.hasPrefix) {
            boxes.append(WeakBox(self, screenPath: screenPath + [name]))
        }
        for subview in subviews {
            subview.leakkit_walk(into: &boxes, screenPath: screenPath, depth: depth + 1)
        }
    }

    /// System-owned / reused view classes that produce false positives.
    private static let leakkit_skippedPrefixes: [String] = [
        "_UI", "UITableViewCell", "UICollectionViewCell",
        "UITableViewWrapperView", "UIScrollView", "UITableView", "UICollectionView",
    ]
}
