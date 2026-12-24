//
//  MigrationService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

extension MigrationService {

    /// 要求準備，等到主內容可以出現或要由使用者決定
    ///
    /// - Returns: 最後的關卡，串流在那之前結束時為 `nil`
    @discardableResult
    func finishPreparing() async -> MigrationStatus.LaunchGate? {
        for await gate in prepare() {
            switch gate {
            case .checking, .preparing:
                continue

            case .blocked, .ready, .legacyStoreUnavailable:
                return gate
            }
        }
        return nil
    }

    /// 目前的狀態
    ///
    /// - Returns: 狀態串流的第一個值
    func currentStatus() async -> MigrationStatus {
        for await status in statuses() {
            return status
        }
        return MigrationStatus()
    }

    /// 等工作都結束後，重新讀出狀態頁的內容
    ///
    /// - Returns: 重新讀出之後的狀態
    func refreshedStatus() async -> MigrationStatus {
        send(.refreshReport)
        await waitUntilIdle()
        return await currentStatus()
    }
}
