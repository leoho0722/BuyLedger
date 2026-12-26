//
//  FxStatusBanner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 匯率工具的載入、錯誤與連線狀態橫幅
struct FxStatusBanner: View {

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

    /// 最新匯率快照時間
    let snapshotDate: Date?

    // MARK: - Body

    /// 狀態橫幅內容
    @ViewBuilder
    var body: some View {
        if isLoading {
            loadingContent
        } else if let errorMessage {
            failureContent(message: errorMessage)
        } else if snapshotDate != nil {
            connectedContent
        }
    }
}

// MARK: - Private Views

private extension FxStatusBanner {

    /// 載入中的狀態內容
    var loadingContent: some View {
        HStack(spacing: LKSpacing.spacing8) {
            ProgressView()
                .controlSize(.small)
                .accessibilityIdentifier(BLAccessibilityID.Fx.loading)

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
                .accessibilityIdentifier(BLAccessibilityID.Fx.loadFailure)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            Button("common.action.button.retry", action: onRetry)
                .buttonStyle(.lk(.plain, size: .medium))
                .accessibilityIdentifier(BLAccessibilityID.Fx.retryButton)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .foregroundStyle(LKColor.warningInk)
        .background(LKColor.warningSubtle, in: LKShape.md)
    }

    /// 已連線的狀態內容
    var connectedContent: some View {
        let timestampFormat: Date.FormatStyle = .dateTime
            .month(.defaultDigits)
            .day(.defaultDigits)
            .hour(.defaultDigits(amPM: .omitted))
            .minute(.twoDigits)
            .locale(locale)
        let timestamp = OptionalPlaceholderFormatStyle(timestampFormat).format(snapshotDate)
        let message = AppLanguage.resolve(
            LocalizedStringResource(
                "fx.rates.message.connectedTimestamp",
                defaultValue: "\(timestamp)"
            ),
            locale: locale
        )

        return LKBanner(message, tone: .success, systemImage: "checkmark.circle.fill")
    }
}

// MARK: - Preview

#Preview("common.action.label.loading") {
    FxStatusBanner(
        errorMessage: nil,
        isLoading: true,
        onRetry: {
        },
        snapshotDate: nil
    )
    .padding()
}

#Preview("已連線") {
    FxStatusBanner(
        errorMessage: nil,
        isLoading: false,
        onRetry: {
        },
        snapshotDate: Date(timeIntervalSince1970: 1_777_000_000)
    )
    .padding()
}

#Preview("載入失敗") {
    FxStatusBanner(
        errorMessage: "fx.rates.message.networkErrorOccurred",
        isLoading: false,
        onRetry: {
        },
        snapshotDate: nil
    )
    .padding()
}
