//
//  FXStatusBanner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 匯率工具的載入、失敗與匯率來源橫幅
struct FXStatusBanner: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時訊息與重試鍵改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 匯率載入失敗訊息
    let errorMessage: LocalizedStringResource?

    /// 是否正在載入匯率
    let isLoading: Bool

    /// 使用者點擊重試時執行的動作
    let onRetry: () -> Void

    /// 匯率的來源與時間；還沒讀到匯率時為 `nil`
    let rateMessage: LocalizedStringResource?

    // MARK: - Body

    /// 狀態橫幅內容
    @ViewBuilder
    var body: some View {
        if isLoading {
            loadingContent
        } else if let errorMessage {
            failureContent(message: errorMessage)
        } else if let rateMessage {
            loadedContent(message: rateMessage)
        }
    }
}

// MARK: - Private Views

private extension FXStatusBanner {

    /// 載入中的狀態內容
    var loadingContent: some View {
        HStack(spacing: LKSpacing.spacing8) {
            ProgressView()
                .controlSize(.small)
                .accessibilityIdentifier(BLAccessibilityID.FX.loading)

            Text("fx.rates.label.updatingExchangeRates")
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
                .accessibilityIdentifier(BLAccessibilityID.FX.loadFailure)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            Button("common.action.button.retry", action: onRetry)
                .buttonStyle(.lk(.plain, size: .medium))
                .accessibilityIdentifier(BLAccessibilityID.FX.retryButton)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .foregroundStyle(LKColor.warningInk)
        .background(LKColor.warningSubtle, in: LKShape.md)
    }

    /// 組出已經讀到匯率的狀態內容
    ///
    /// - Parameter message: 匯率的來源與時間
    /// - Returns: 成功狀態內容
    func loadedContent(message: LocalizedStringResource) -> some View {
        LKBanner(
            AppLanguage(locale: locale).resolve(message),
            tone: .success,
            systemImage: "checkmark.circle.fill"
        )
    }
}

// MARK: - Preview

#Preview("common.action.label.loading") {
    FXStatusBanner(
        errorMessage: nil,
        isLoading: true,
        onRetry: {
        },
        rateMessage: nil
    )
    .padding()
}

#if DEBUG

#Preview("已讀到匯率") {
    FXStatusBanner(
        errorMessage: nil,
        isLoading: false,
        onRetry: {
        },
        rateMessage: FXViewState.sample.rateStatusMessage(
            timeZone: .gmt,
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#endif

#Preview("載入失敗") {
    FXStatusBanner(
        errorMessage: "fx.rates.message.networkErrorOccurred",
        isLoading: false,
        onRetry: {
        },
        rateMessage: nil
    )
    .padding()
}
