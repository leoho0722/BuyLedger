//
//  BLUITestOrdersQueryFault.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

#if DEBUG

import BuyLedgerShared
import KotlinRuntime

/// 依啟動參數決定共用 Store 的訂單查詢要不要失敗，和 TCA 畫面使用同一個 `-BLUITestLoadFailure`
final class BLUITestOrdersQueryFault: KotlinBase, OrdersQueryFault {

    // MARK: - Properties

    /// 只讓第一次讀取失敗的關卡；每次都失敗時為 `nil`
    private let firstReadGate: BLUITestFirstReadGate?

    /// 失敗前等待的時長；不延遲時為 `nil`
    private let readDelay: Duration?

    /// 等待指定的時長
    private let sleep: Sleep

    // MARK: - Init

    /// 依啟動參數建立；沒有要求訂單讀取失敗時為 `nil`
    ///
    /// - Parameters:
    ///   - configuration: UI 測試啟動設定
    ///   - sleep: 等待指定的時長
    init?(configuration: BLUITestConfiguration, sleep: @escaping Sleep) {
        switch configuration.loadFailure {
        case .orders, .ordersDelayed:
            firstReadGate = nil

        case .ordersFirstReadOnly:
            firstReadGate = BLUITestFirstReadGate()

        case .none, .campaigns, .lookups, .exchangeRatesDelayed:
            return nil
        }
        readDelay = configuration.readDelay
        self.sleep = sleep
        super.init()
    }

    // MARK: - Internal Method

    /// 等完要求的時長之後，決定這次讀取要不要失敗
    ///
    /// - Returns: 這次讀取是否失敗
    /// - Throws: 等待途中被取消時丟出錯誤
    func shouldFail() async throws -> Bool {
        if let readDelay {
            try await sleep(readDelay)
        }
        guard let firstReadGate else {
            return true
        }
        return firstReadGate.consumeFailure()
    }
}

// MARK: - Nested Types

extension BLUITestOrdersQueryFault {

    /// 等待指定時長的函式型別
    typealias Sleep = @Sendable (_ duration: Duration) async throws -> Void
}

#endif
