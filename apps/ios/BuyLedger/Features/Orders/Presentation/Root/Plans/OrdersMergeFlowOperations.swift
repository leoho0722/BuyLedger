//
//  OrdersMergeFlowOperations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/2.
//

import Foundation

/// 依來源訂單與表單選項計算合併後的訂單，交給容器呈現
enum OrdersMergeFlowOperations {}

// MARK: - Internal Method

extension OrdersMergeFlowOperations {

    /// 由選定的來源訂單與付款方式建立合併後的訂單
    ///
    /// - Parameters:
    ///   - primary: 主訂單
    ///   - secondary: 副訂單
    ///   - paymentMethods: 目前可用的付款方式與無卡旗標
    ///   - now: 「現在」時間，供計算合併後的訂單使用
    /// - Returns: 供確認表單預填的合併後訂單
    static func mergeCandidateCompleted(
        primary: LedgerOrder,
        secondary: LedgerOrder,
        paymentMethods: [PaymentMethodInfo],
        now: Date
    ) -> LedgerOrder {
        let cardlessNames = Set(paymentMethods.filter(\.isCardless).map(\.name))
        return OrderMerge.merged(
            primary: primary,
            secondary: secondary,
            now: now,
            isCardless: { cardlessNames.contains($0) }
        )
    }

    /// 以合併後的訂單、保留照片與現有選項建立確認表單
    ///
    /// - Parameters:
    ///   - merged: 合併後的訂單
    ///   - keptPhotos: 使用者保留的照片
    ///   - options: 容器依現有主檔與注入行事曆建立的表單選項
    ///   - newFormID: 確認表單 instance 的穩定識別值
    ///   - currentDate: 「現在」時間，供表單初始化使用
    ///   - defaultCurrency: 容器提供的新訂單預設幣別
    /// - Returns: 尚未修改、含合併來源與保留照片的確認表單
    static func mergeConfirmationReady(
        merged: LedgerOrder,
        keptPhotos: [Data],
        options: OrderEditOptions,
        newFormID: UUID,
        currentDate: Date,
        defaultCurrency: CurrencyCode
    ) -> OrderEditFeature.State {
        OrderEditFeature.State(
            id: newFormID,
            options: options,
            currentDate: currentDate,
            defaultCurrency: defaultCurrency,
            prefill: OrderEditFeature.State.Prefill(
                draft: OrderDraft(original: merged, currentDate: currentDate),
                mergeSourceIDs: merged.mergedSourceIDs,
                keptPhotos: keptPhotos
            )
        )
    }
}
