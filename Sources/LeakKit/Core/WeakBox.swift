//
//  WeakBox.swift
//  LeakKit
//
//  A weak handle to an object that is *supposed* to deallocate, plus the
//  metadata we need to describe it if it doesn't.
//

import Foundation

final class WeakBox {

    weak var object: AnyObject?
    let className: String
    let screenPath: [String]
    let createdAt: Date

    init(_ object: AnyObject, name: String? = nil, screenPath: [String]) {
        self.object = object
        self.className = name ?? WeakBox.className(of: object)
        self.screenPath = screenPath
        self.createdAt = Date()
    }

    /// `true` while the watched object is still alive (i.e. not yet freed).
    var isAlive: Bool { object != nil }

    static func className(of object: AnyObject) -> String {
        String(describing: type(of: object))
    }
}
