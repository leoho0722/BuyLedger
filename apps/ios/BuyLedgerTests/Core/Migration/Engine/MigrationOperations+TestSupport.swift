//
//  MigrationOperations+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared

@testable import BuyLedger

extension MigrationOperations {

    /// 執行一件工作，不看執行中的模式
    ///
    /// - Parameter request: 要執行的工作
    /// - Returns: 結束後的模式
    func perform(_ request: MigrationRequest) async -> MigrationMode {
        await perform(request) { _ in }
    }

    /// 結束這次啟動，關閉共用資料庫的連線
    ///
    /// - Throws: 所在的工作被取消時丟出錯誤
    func terminate() async throws {
        try await ledger.environment.object.close()
    }
}
