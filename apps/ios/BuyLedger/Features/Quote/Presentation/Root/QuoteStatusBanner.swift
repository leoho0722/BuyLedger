//
//  QuoteStatusBanner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 報價試算的載入與提示狀態橫幅
struct QuoteStatusBanner: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時訊息與重試鍵改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 是否還有比例留給成本；沒有時顯示可用比例用盡的提示
    let hasAvailableShare: Bool

    /// 是否正在載入匯率
    let isLoading: Bool

    /// 使用者點擊重試時執行的動作
    let onRetry: () -> Void

    /// 匯率不可用時顯示的原因
    let rateUnavailableReason: LocalizedStringResource?

    /// 可用比例用盡時顯示的提示：目標毛利加上以售價收取的費用必須低於 100%
    let targetMarginLimitMessage: LocalizedStringResource

    // MARK: - Body

    /// 狀態橫幅內容
    @ViewBuilder
    var body: some View {
        if isLoading {
            loadingContent
        } else if let rateUnavailableReason {
            failureContent(message: rateUnavailableReason)
        } else if !hasAvailableShare {
            marginWarningContent
        }
    }
}

// MARK: - Private Views

private extension QuoteStatusBanner {

    /// 載入中的狀態內容
    var loadingContent: some View {
        HStack(spacing: LKSpacing.spacing8) {
            ProgressView()
                .controlSize(.small)
                .accessibilityIdentifier(BLAccessibilityID.Quote.loading)

            Text("quote.calculator.label.loadingExchangeRates")
                .font(LKFont.callout)
                .foregroundStyle(LKColor.textSecondary)

            Spacer()
        }
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .background(LKColor.bgSubtle, in: LKShape.md)
    }

    /// 組出載入失敗的狀態內容
    ///
    /// - Parameter message: 要顯示的失敗訊息
    /// - Returns: 失敗狀態內容
    /// - Note: 失敗訊息要掛識別碼，`LKBanner` 只收字串掛不上，因此以相同的警示色自行排版
    func failureContent(message: LocalizedStringResource) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: LKSpacing.spacing12))

        return layout {
            Image(systemName: "exclamationmark.triangle.fill")

            Text(message)
                .font(LKFont.callout)
                .accessibilityIdentifier(BLAccessibilityID.Quote.loadFailure)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            Button {
                onRetry()
            } label: {
                Text("common.action.button.retry")
            }
            .buttonStyle(.lk(.plain, size: .medium))
            .accessibilityIdentifier(BLAccessibilityID.Quote.retryButton)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .foregroundStyle(LKColor.warningInk)
        .background(LKColor.warningSubtle, in: LKShape.md)
    }

    /// 目標毛利過高的提示內容
    var marginWarningContent: some View {
        HStack(spacing: LKSpacing.spacing12) {
            Image(systemName: "info.circle.fill")

            Text(targetMarginLimitMessage)
                .font(LKFont.callout)
                .accessibilityIdentifier(BLAccessibilityID.Quote.marginLimitMessage)

            Spacer()
        }
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .foregroundStyle(LKColor.textSecondary)
        .background(LKColor.bgSubtle, in: LKShape.md)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("common.action.label.loading") {
    QuoteStatusBanner(
        hasAvailableShare: true,
        isLoading: true,
        onRetry: {
        },
        rateUnavailableReason: nil,
        targetMarginLimitMessage: QuoteViewState.sample.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("匯率不可用") {
    QuoteStatusBanner(
        hasAvailableShare: true,
        isLoading: false,
        onRetry: {
        },
        rateUnavailableReason: "quote.calculator.message.exchangeRateUnavailable",
        targetMarginLimitMessage: QuoteViewState.sample.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("可用比例用盡") {
    QuoteStatusBanner(
        hasAvailableShare: false,
        isLoading: false,
        onRetry: {
        },
        rateUnavailableReason: nil,
        targetMarginLimitMessage: QuoteViewState.sample.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#endif
