//
//  OrdersListLoadFailureRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/9.
//

import LeoKit
import SwiftUI

/// 訂單清單載入失敗時的清單列，顯示失敗訊息與重試鍵，供 compact 與 regular 版面共用
struct OrdersListLoadFailureRow: View {

    // MARK: - Properties

    /// 內容的水平內距，由呼叫端依所在欄位決定
    let horizontalInset: CGFloat

    /// 描述載入失敗原因的訊息
    let message: LocalizedStringResource

    /// 使用者點擊重試時執行的動作
    let onRetry: () -> Void

    // MARK: - Body

    /// 由上而下是失敗訊息與重試鍵
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            failureMessage

            retryButton
        }
        .padding(.top, LKSpacing.spacing16)
        .padding(.horizontal, horizontalInset)
    }
}

// MARK: - Private Views

private extension OrdersListLoadFailureRow {

    /// 紅色的載入失敗訊息
    var failureMessage: some View {
        Text(message)
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.dangerInk)
            .accessibilityIdentifier(BLAccessibilityID.Orders.listLoadFailure)
    }

    /// 重試鍵，標籤的最小尺寸取 `LKSize.tapMinIos`，文字維持與失敗訊息左對齊
    var retryButton: some View {
        Button {
            onRetry()
        } label: {
            Text("common.action.button.retry")
                .frame(
                    minWidth: LKSize.tapMinIos,
                    minHeight: LKSize.tapMinIos,
                    alignment: .leading
                )
                .font(LKFont.footnote.weight(.semibold))
                .foregroundStyle(LKColor.brand)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier(BLAccessibilityID.Orders.listLoadFailureRetryButton)
    }
}

// MARK: - Preview

#Preview("訂單清單載入失敗") {
    OrdersListLoadFailureRow(
        horizontalInset: LKSpacing.spacing16,
        message: "orders.general.message.ordersLoadFailed"
    ) {
    }
}
