//
//  CampaignOrdersLoadFailureRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 讀不到訂單時的說明與重試鍵，開團清單放在最上方，詳情放在結算之前或取代結算與分貨
struct CampaignOrdersLoadFailureRow: View {

    // MARK: - Properties

    /// 說明的 accessibility identifier
    let messageIdentifier: String

    /// 點擊重試時執行的動作
    let onRetry: () -> Void

    /// 重試鍵的 accessibility identifier
    let retryIdentifier: String

    // MARK: - Body

    /// 由上而下是失敗訊息與重試鍵
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            Text("orders.general.message.ordersLoadFailed")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.dangerInk)
                .accessibilityIdentifier(messageIdentifier)

            retryButton
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Private Views

private extension CampaignOrdersLoadFailureRow {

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
                .foregroundStyle(LKColor.brandInk)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier(retryIdentifier)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("讀不到訂單") {
    CampaignOrdersLoadFailureRow(
        messageIdentifier: BLAccessibilityID.Campaigns.listOrdersLoadFailure,
        onRetry: {},
        retryIdentifier: BLAccessibilityID.Campaigns.listOrdersLoadFailureRetryButton
    )
    .padding(LKSpacing.spacing16)
}

#endif
