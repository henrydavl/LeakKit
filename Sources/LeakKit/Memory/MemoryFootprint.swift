//
//  MemoryFootprint.swift
//  LeakKit
//
//  Reads the same numbers the system uses to decide jetsam, not `resident_size`
//  (which over-reports). `phys_footprint` matches Xcode's Memory gauge.
//

import Foundation
import Darwin

enum MemoryFootprint {

    struct Snapshot: Equatable {
        /// Dirty + compressed memory attributed to this process (bytes).
        let phys: UInt64
        /// Bytes still available before this process is jetsammed (bytes).
        let available: UInt64
        let takenAt: Date

        init(phys: UInt64, available: UInt64, takenAt: Date = Date()) {
            self.phys = phys
            self.available = available
            self.takenAt = takenAt
        }
    }

    static func current() -> Snapshot {
        Snapshot(phys: physFootprint(), available: availableMemory())
    }

    /// `task_vm_info_data_t.phys_footprint` via `task_info(TASK_VM_INFO)`.
    static func physFootprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer -> kern_return_t in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        if result == KERN_SUCCESS, info.phys_footprint > 0 {
            return UInt64(info.phys_footprint)
        }
        // Fallback for environments where TASK_VM_INFO is unavailable/empty
        // (some simulators): use resident_size from the basic task info.
        return residentSize()
    }

    /// `mach_task_basic_info.resident_size` — broader availability than
    /// `phys_footprint`, used only as a fallback.
    static func residentSize() -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer -> kern_return_t in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info.resident_size : 0
    }

    /// Remaining headroom before jetsam. iOS 13+ (we require iOS 15).
    static func availableMemory() -> UInt64 {
        UInt64(os_proc_available_memory())
    }
}
