//
//  MemoryFootprintSampler.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Darwin
import Foundation

/// 從建立到停止，每 5 毫秒讀一次行程的記憶體用量並記下最大值
struct MemoryFootprintSampler {

    // MARK: - Properties

    /// 開始時的用量，單位是位元組
    private let baseline: Int

    /// 反覆讀取用量的工作，結束時交出最大值
    private let sampling: Task<Int, Never>

    // MARK: - Init

    /// 開始讀取
    init() {
        baseline = Self.currentFootprint
        sampling = Task {
            var peak = 0
            while !Task.isCancelled {
                peak = max(peak, Self.currentFootprint)
                try? await Task.sleep(for: .milliseconds(5)) // 失敗可忽略，因為取消後迴圈就結束
            }
            return max(peak, Self.currentFootprint)
        }
    }
}

// MARK: - Computed Properties

private extension MemoryFootprintSampler {

    /// 行程目前的記憶體用量，讀不到時為 0
    static var currentFootprint: Int {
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

// MARK: - Internal Method

extension MemoryFootprintSampler {

    /// 停止讀取
    ///
    /// - Returns: 用量比開始時增加的最大值，單位是位元組
    func stop() async -> Int {
        sampling.cancel()
        return await sampling.value - baseline
    }
}
