//
//  MemoryFootprintSampler.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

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
        let reader = MemoryFootprintReader()
        baseline = reader.currentBytes
        sampling = Task {
            var peak = 0
            while !Task.isCancelled {
                peak = max(peak, reader.currentBytes)
                try? await Task.sleep(for: .milliseconds(5)) // 失敗可忽略，因為取消後迴圈就結束
            }
            return max(peak, reader.currentBytes)
        }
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
