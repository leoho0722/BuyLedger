//
//  SyntheticOrderListTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import KotlinCoroutineSupport

@testable import BuyLedger

/// 使用合成訂單清單 Store 的測試共用的準備與等待
@MainActor
enum SyntheticOrderListTestSupport {

}

// MARK: - Internal Method

extension SyntheticOrderListTestSupport {

    /// 建立自己的共用物件與 Store，等列建立完成後執行測試，結束時關閉並刪除
    ///
    /// - Parameters:
    ///   - rowCount: 清單的筆數
    ///   - body: 使用 Store 的測試
    /// - Returns: `body` 的結果
    /// - Throws: 建立暫存目錄、等待列、`body` 或收尾失敗時丟出錯誤
    static func withStore<Result>(
        rowCount: Int32 = 240,
        _ body: @MainActor (SyntheticOrderListStoreFacade) async throws -> Result
    ) async throws -> Result {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport.makeEnvironment(in: directory))
        let facade = makeSyntheticOrderListStore(
            environment: environment.object,
            rowCount: rowCount
        )
        try await waitForRows(of: facade, generation: 1)
        let result = try await body(facade)
        facade.close()
        try await environment.object.close()
        try directory.remove()
        return result
    }

    /// 等到列至少建立過指定的次數
    ///
    /// - Parameters:
    ///   - facade: 建立列的 Store
    ///   - generation: 要等到的次數
    /// - Throws: 等待期間被取消時丟出錯誤
    static func waitForRows(
        of facade: SyntheticOrderListStoreFacade,
        generation: Int32
    ) async throws {
        for try await state in facade.state.asAsyncSequence() {
            guard state.generation < generation else {
                return
            }
        }
    }

    /// 以畫面使用的對映方式建立 handle
    ///
    /// - Parameters:
    ///   - facade: 共用模組建立的 Store
    ///   - faults: 收讀不懂的欄位的紀錄
    /// - Returns: 新的 handle
    static func makeHandle(
        facade: SyntheticOrderListStoreFacade,
        faults: EventLog = EventLog()
    ) -> SyntheticOrderListHandle {
        let mapping = SyntheticOrderListMapping(
            reader: SyntheticFieldReader(record: { faults.append($0) })
        )
        return SyntheticOrderListHandle(
            source: SharedStoreSource(
                facade: facade,
                makeViewState: { mapping.makeViewState(from: $0) }
            )
        )
    }
}
