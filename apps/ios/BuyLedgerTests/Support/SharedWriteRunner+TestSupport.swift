//
//  SharedWriteRunner+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension SharedWriteRunner {

    /// 不處理讀不懂的結果，也沒有人等待寫入結束
    static var untracked: SharedWriteRunner {
        SharedWriteRunner(pendingWrites: PendingWorkCounter(), onUnreadableResult: {})
    }
}
