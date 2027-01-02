//
//  MemoryFootprintReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/31.
//

import Darwin

/// 讀取行程的記憶體用量
struct MemoryFootprintReader: Sendable {

}

// MARK: - Computed Properties

extension MemoryFootprintReader {

    /// 行程目前的記憶體用量，單位是位元組；讀不到時為 0
    var currentBytes: Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }
}
