//
//  OrderDetailViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 訂單詳情交給父層處理的輸出
enum OrderDetailViewOutput: Equatable, Sendable {

    /// 前往另一個畫面，編輯表單與合併都由父層呈現
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)

    /// 訂單已經不存在，要關閉詳情
    case closeRequested

    /// 詳情要關閉，由父層在關閉後告知使用者的事
    ///
    /// - Parameter notice: 要告知使用者的事
    case noticeRaised(OrderDetailNotice)
}

// MARK: - Init

extension OrderDetailViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.orderdetail.OrderDetailOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))

        case .closeRequested:
            self = .closeRequested

        case .noticeRaised(let noticeRaised):
            self = .noticeRaised(OrderDetailNotice(noticeRaised.value.notice))
        }
    }
}
