//
//  BLUITestLedgerQueryFault.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

#if DEBUG

import BuyLedgerSharedDebugSupport
import KotlinRuntime

/// 依啟動參數 `-BLUITestLoadFailure` 決定共用 Store 的帳本查詢要不要失敗
final class BLUITestLedgerQueryFault: KotlinBase, SharedDebugSupport.LedgerQueryFault {

    // MARK: - Properties

    /// 要失敗的查詢，其他查詢照常讀取
    private let failingTarget: SharedDebugSupport.LedgerQueryTarget

    /// 只讓第一次讀取失敗的關卡；每次都失敗時為 `nil`
    private let firstReadGate: BLUITestFirstReadGate?

    /// 失敗前等待的時長；不延遲時為 `nil`
    private let readDelay: Duration?

    /// 等待指定的時長
    private let sleep: Sleep

    // MARK: - Init

    /// 依啟動參數建立；沒有要求帳本查詢失敗時為 `nil`
    ///
    /// - Parameters:
    ///   - configuration: UI 測試啟動設定
    ///   - sleep: 等待指定的時長
    init?(configuration: BLUITestConfiguration, sleep: @escaping Sleep) {
        switch configuration.loadFailure {
        case .orders, .ordersDelayed:
            failingTarget = .ORDERS
            firstReadGate = nil

        case .ordersFirstReadOnly:
            failingTarget = .ORDERS
            firstReadGate = BLUITestFirstReadGate()

        case .campaigns:
            failingTarget = .CAMPAIGNS
            firstReadGate = nil

        case .lookups:
            failingTarget = .LOOKUPS
            firstReadGate = nil

        case .none, .exchangeRatesDelayed, .aiModels, .aiModelsFirstReadOnly:
            return nil
        }
        readDelay = configuration.readDelay
        self.sleep = sleep
        super.init()
    }

    // MARK: - Internal Method

    /// 決定這次讀取要不要失敗，要失敗時先等完要求的時長，照常讀取時不等待
    ///
    /// - Parameter target: 要執行的讀取
    /// - Returns: 這次讀取是否失敗
    /// - Throws: 等待途中被取消時丟出錯誤
    func shouldFail(target: SharedDebugSupport.LedgerQueryTarget) async throws -> Bool {
        guard target == failingTarget, firstReadGate?.consumeFailure() ?? true else {
            return false
        }
        if let readDelay {
            try await sleep(readDelay)
        }
        return true
    }
}

// MARK: - Nested Types

extension BLUITestLedgerQueryFault {

    /// 等待指定時長的函式型別
    typealias Sleep = @Sendable (_ duration: Duration) async throws -> Void
}

#endif
