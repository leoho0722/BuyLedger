//
//  OrderMergeViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 合併流程交給父層處理的輸出
enum OrderMergeViewOutput: Equatable, Sendable {

    /// 已選好要合併的訂單與保留的照片，由父層開啟確認表單
    ///
    /// - Parameter seed: 開啟確認表單的方式，原樣交給表單的 Store
    case sourcesSelected(seed: OrderFormSeed)

    /// 使用者取消，或主訂單不能再合併，要關閉合併流程
    case closeRequested
}

// MARK: - Init

extension OrderMergeViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.ordermerge.OrderMergeOutput) {
        switch output.sealedType() {
        case .sourcesSelected(let selected):
            self = .sourcesSelected(seed: OrderFormSeed(selected.value.seed))

        case .closeRequested:
            self = .closeRequested
        }
    }
}
