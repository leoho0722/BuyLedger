//
//  LedgerWriterWaitSampler.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData

@testable import BuyLedger

/// 從建立到停止，反覆進入寫入器的排他區段並記下最久等了多久；使用者在那時存檔就要等這麼久
struct LedgerWriterWaitSampler {

    // MARK: - Properties

    /// 反覆等待的工作，結束時交出最長的一次
    private let sampling: Task<Duration, Never>

    // MARK: - Init

    /// 開始量測
    ///
    /// - Parameter writer: 要量測的寫入器
    init(_ writer: KotlinReference<SharedData.LedgerWriter>) {
        sampling = Task {
            let clock = ContinuousClock()
            var longestWait = Duration.zero
            while !Task.isCancelled {
                let start = clock.now
                await writer.performExclusively {}
                longestWait = max(longestWait, start.duration(to: clock.now))
                try? await Task.sleep(for: .milliseconds(5)) // 失敗可忽略，因為取消後迴圈就結束
            }
            return longestWait
        }
    }
}

// MARK: - Internal Method

extension LedgerWriterWaitSampler {

    /// 停止量測
    ///
    /// - Returns: 最久的一次等待
    func stop() async -> Duration {
        sampling.cancel()
        return await sampling.value
    }
}
