//
//  OrderMerge.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/6/6.
//

import Foundation

/// 計算兩筆訂單合併後的新訂單內容
enum OrderMerge {

    // MARK: - Properties

    /// 備註分隔線：獨立一行的多個 dash
    private static let notesSeparator = "----------"
}

// MARK: - Nested Types

extension OrderMerge {

    /// 合併後付款方式相關欄位的來源資料
    private struct PaymentMethodSource {

        /// 合併後的付款方式名稱
        let paymentMethod: String

        /// 合併後的對帳狀態
        let reconciliationStatus: String
    }
}

// MARK: - Internal Method

extension OrderMerge {

    /// 依合併規則整合兩筆訂單，產生合併後的新訂單
    ///
    /// - Parameters:
    ///   - primary: 主訂單 (發起合併的那筆)
    ///   - secondary: 副訂單 (使用者選定的那筆)
    ///   - now: 合併當下時間；呼叫端應從 `@Dependency(\.date)` 取得
    ///   - isCardless: 由付款方式旗標判定是否為無卡付款
    /// - Returns: 合併後的訂單；客戶、訂單狀態、幣別、訂單來源與收款狀態沿用主訂單
    /// - Note: 編號在儲存時才產生，空字串表示尚未指派
    static func merged(
        primary: LedgerOrder,
        secondary: LedgerOrder,
        now: Date,
        isCardless: (String) -> Bool
    ) -> LedgerOrder {
        let paymentSource = paymentMethodSource(
            primary: primary,
            secondary: secondary,
            isCardless: isCardless
        )

        return primary.rebuilt(
            id: "",
            date: now,
            items: primary.items + secondary.items,
            itemCost: primary.itemCost + secondary.itemCost,
            domesticShipping: primary.domesticShipping + secondary.domesticShipping,
            internationalShipping: primary.internationalShipping + secondary.internationalShipping,
            foreignDomesticShipping: primary.foreignDomesticShipping
                + secondary.foreignDomesticShipping,
            cardFeeRate: weightedRate(
                primary.cardFeeRate,
                secondary.cardFeeRate,
                primary: primary,
                secondary: secondary
            ),
            platformFeeRate: weightedRate(
                primary.platformFeeRate,
                secondary.platformFeeRate,
                primary: primary,
                secondary: secondary
            ),
            paymentFeeRate: weightedRate(
                primary.paymentFeeRate,
                secondary.paymentFeeRate,
                primary: primary,
                secondary: secondary
            ),
            chargedAmount: primary.chargedAmount + secondary.chargedAmount,
            cardlessDeductionAmount: primary.cardlessDeductionAmount
                + secondary.cardlessDeductionAmount,
            cardlessSupplementAmount: primary.cardlessSupplementAmount
                + secondary.cardlessSupplementAmount,
            categories: orderedUnion(primary.categories, secondary.categories),
            paymentMethod: paymentSource.paymentMethod,
            notes: mergedNotes(primary.notes, secondary.notes),
            reconciliationStatus: paymentSource.reconciliationStatus,
            campaignNames: orderedUnion(primary.campaignNames, secondary.campaignNames),
            isCashOnDelivery: false,
            photos: primary.photos + secondary.photos,
            mergedSourceIDs: [primary.id, secondary.id]
        )
    }
}

// MARK: - Private Method

private extension OrderMerge {

    /// 保序聯集：主訂單元素在前，去除重複
    ///
    /// - Parameters:
    ///   - primary: 主訂單的名稱陣列
    ///   - secondary: 副訂單的名稱陣列
    /// - Returns: 聯集結果
    static func orderedUnion(_ primary: [String], _ secondary: [String]) -> [String] {
        var seen = Set<String>()
        return (primary + secondary).filter { seen.insert($0).inserted }
    }

    /// 依客戶實付計算加權平均比例；分母為 0 時沿用主訂單
    ///
    /// - Parameters:
    ///   - primaryRate: 主訂單比例
    ///   - secondaryRate: 副訂單比例
    ///   - primary: 主訂單 (取實付作權重)
    ///   - secondary: 副訂單 (取實付作權重)
    /// - Returns: 合併後比例
    static func weightedRate(
        _ primaryRate: Decimal,
        _ secondaryRate: Decimal,
        primary: LedgerOrder,
        secondary: LedgerOrder
    ) -> Decimal {
        let totalCharged = primary.chargedAmount + secondary.chargedAmount
        guard totalCharged > 0 else {
            return primaryRate
        }

        let weightedTotal = primaryRate * primary.chargedAmount
            + secondaryRate * secondary.chargedAmount
        let weighted = weightedTotal / totalCharged
        return max(0, min(1, weighted))
    }

    /// 合併兩筆備註；以分隔線連接非空內容
    ///
    /// - Parameters:
    ///   - primaryNotes: 主訂單備註
    ///   - secondaryNotes: 副訂單備註
    /// - Returns: 合併後備註
    static func mergedNotes(_ primaryNotes: String, _ secondaryNotes: String) -> String {
        let trimmedPrimary = primaryNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSecondary = secondaryNotes.trimmingCharacters(in: .whitespacesAndNewlines)

        switch (trimmedPrimary.isEmpty, trimmedSecondary.isEmpty) {
        case (false, false):
            return "\(trimmedPrimary)\n\(notesSeparator)\n\(trimmedSecondary)"

        case (false, true):
            return trimmedPrimary

        case (true, false):
            return trimmedSecondary

        case (true, true):
            return ""
        }
    }

    /// 選擇合併後的付款方式與對帳狀態
    ///
    /// - Parameters:
    ///   - primary: 主訂單
    ///   - secondary: 副訂單
    ///   - isCardless: 判斷付款方式是否為無卡付款的 closure
    /// - Returns: 合併後的付款方式與對帳狀態
    private static func paymentMethodSource(
        primary: LedgerOrder,
        secondary: LedgerOrder,
        isCardless: (String) -> Bool
    ) -> PaymentMethodSource {
        let source: LedgerOrder
        if primary.paymentMethod == secondary.paymentMethod {
            source = primary
        } else if isCardless(secondary.paymentMethod), !isCardless(primary.paymentMethod) {
            // 任一方為無卡付款時，以無卡規則計算
            source = secondary
        } else {
            source = primary
        }

        return PaymentMethodSource(
            paymentMethod: source.paymentMethod,
            reconciliationStatus: source.reconciliationStatus
        )
    }
}
