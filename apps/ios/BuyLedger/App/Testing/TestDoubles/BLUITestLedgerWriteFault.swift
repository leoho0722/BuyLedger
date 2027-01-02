//
//  BLUITestLedgerWriteFault.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

#if DEBUG

import BuyLedgerSharedDebugSupport
import KotlinRuntime

/// 依啟動參數決定共用 Store 的主檔、開團與刪除訂單的寫入要不要失敗，訂單的其他寫入照常
final class BLUITestLedgerWriteFault: KotlinBase, SharedDebugSupport.LedgerWriteFault {

    // MARK: - Properties

    /// 主檔寫入是否全部失敗
    private let failsLookupWrites: Bool

    /// 商品類別的新增與刪除是否交錯失敗
    private let staggersCategoryWrites: Bool

    /// 開團寫入是否失敗
    private let failsCampaignWrites: Bool

    /// 刪除訂單是否失敗
    private let failsOrderDeletion: Bool

    /// 等待指定的時長
    private let sleep: Sleep

    /// 商品類別新增送出的訊號，等待中的刪除收到後才失敗
    private let categoryAdditions: AsyncStream<Void>

    /// 送出商品類別新增訊號的入口
    private let categoryAdditionSignal: AsyncStream<Void>.Continuation

    // MARK: - Init

    /// 依啟動參數建立；沒有要求任何寫入失敗時為 `nil`
    ///
    /// - Parameters:
    ///   - configuration: UI 測試啟動設定
    ///   - sleep: 等待指定的時長
    init?(configuration: BLUITestConfiguration, sleep: @escaping Sleep) {
        guard configuration.shouldFailLookupWrites
                || configuration.shouldStaggerCategoryWriteFailures
                || configuration.shouldFailCampaignWrites
                || configuration.shouldFailOrderDeletion else {
            return nil
        }
        failsLookupWrites = configuration.shouldFailLookupWrites
        staggersCategoryWrites = configuration.shouldStaggerCategoryWriteFailures
        failsCampaignWrites = configuration.shouldFailCampaignWrites
        failsOrderDeletion = configuration.shouldFailOrderDeletion
        self.sleep = sleep
        (categoryAdditions, categoryAdditionSignal) = AsyncStream<Void>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        super.init()
    }

    // MARK: - Internal Method

    /// 決定這次寫入要不要失敗；交錯模式下刪除類別等到新增類別送出，新增類別稍後才回覆
    ///
    /// - Parameter target: 要執行的寫入
    /// - Returns: 這次寫入是否失敗
    /// - Throws: 介面要求的宣告，這個實作不丟出錯誤
    func shouldFail(target: SharedDebugSupport.LedgerWriteTarget) async throws -> Bool {
        switch target {
        case .CAMPAIGN:
            return failsCampaignWrites

        case .ORDER_REMOVAL:
            return failsOrderDeletion

        case .ORDER_CREATION, .ORDER_SAVE, .ORDER_STATUS_UPDATE, .ORDER_RECEIPT_STATUS_UPDATE,
             .ORDER_MERGE:
            // 沒有對應的啟動參數
            return false

        case .CATEGORY_ADDITION:
            guard !failsLookupWrites else {
                return true
            }
            guard staggersCategoryWrites else {
                return false
            }
            categoryAdditionSignal.yield(())
            categoryAdditionSignal.finish()
            // 延後新增的回覆，讓刪除在新增表單還開著時先失敗
            try? await sleep(.seconds(10)) // 失敗可忽略，因為取消延遲後仍回覆寫入失敗
            return true

        case .CATEGORY_REMOVAL:
            guard !failsLookupWrites else {
                return true
            }
            guard staggersCategoryWrites else {
                return false
            }
            var additions = categoryAdditions.makeAsyncIterator()
            _ = await additions.next()
            return true

        case .OTHER_LOOKUP:
            return failsLookupWrites
        }
    }
}

// MARK: - Nested Types

extension BLUITestLedgerWriteFault {

    /// 等待指定時長的函式型別
    typealias Sleep = @Sendable (_ duration: Duration) async throws -> Void
}

#endif
