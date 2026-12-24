//
//  LaunchBlockView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import SwiftUI

/// 資料遷移不能讓主內容出現時顯示的阻擋畫面
struct LaunchBlockView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 隨 Dynamic Type 文字大小縮放的圖示大小
    @ScaledMetric private var iconSize: CGFloat = 44

    /// 提供阻擋的原因，並接收使用者選擇的 Store
    @Bindable var store: StoreOf<LaunchBlockFeature>

    // MARK: - Body

    /// 阻擋畫面的骨架：內容置中並限寬 520，放不下時可以捲動，確認以 alert 呈現
    var body: some View {
        ScrollView {
            content
                .padding(BLSpacing.section)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(.blPlainBackground)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.root)
        .alert($store.scope(\.destination?.alert, action: \.destination.alert))
    }
}

// MARK: - Private Views

private extension LaunchBlockView {

    /// 圖示、標題、說明與可以選擇的動作
    var content: some View {
        VStack(spacing: BLSpacing.extraLarge) {
            Image(systemName: reason.iconName)
                .font(.system(size: iconSize))
                .foregroundStyle(BLTone.warning.indicator)
                .accessibilityHidden(true)

            Text(reason.title)
                .blTextStyle(.title2)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            explanation

            if reason.showsOrderCounts {
                orderCounts
            }

            if store.block.hasFailedResolution {
                failedResolutionMessage
            }

            resolutionButtons
        }
    }

    /// 發生了什麼事、受影響的訂單，以及重試以外的處理方式
    var explanation: some View {
        VStack(spacing: BLSpacing.medium) {
            Text(reason.message(locale: locale))

            if !reason.orderIDsMissingPhotos.isEmpty {
                Text(
                    verbatim: reason.orderIDsMissingPhotos
                        .formatted(.ideographicCommaList(omitsBlank: false))
                )
                .blTextStyle(.footnote)
                .monospacedDigit()
            }

            if let hint = reason.hint {
                Text(hint)
                    .blTextStyle(.footnote)
                    .foregroundStyle(.blSecondaryLabel)
            }
        }
        .multilineTextAlignment(.center)
    }

    /// 兩個資料庫的訂單筆數，讀不到的一邊顯示「—」
    var orderCounts: some View {
        VStack(spacing: BLSpacing.small) {
            LabeledContent(reason.legacyOrdersTitle) {
                Text(verbatim: formatted(store.block.legacyOrderCount))
            }

            LabeledContent("launch.block.label.sharedOrders") {
                Text(verbatim: formatted(store.block.sharedOrderCount))
            }
        }
        .monospacedDigit()
    }

    /// 上一次選的動作沒有做完時的說明
    var failedResolutionMessage: some View {
        Text("launch.block.message.resolutionFailed")
            .blTextStyle(.footnote)
            .foregroundStyle(BLTone.destructive.onSurface)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.failedMessage)
    }

    /// 只列出這個原因可以選擇的動作
    @ViewBuilder
    var resolutionButtons: some View {
        if !reason.resolutions.isEmpty {
            VStack(spacing: BLSpacing.medium) {
                ForEach(reason.resolutions, id: \.self) { resolution in
                    resolutionButton(resolution)
                }
            }
            .controlSize(.large)
        }
    }

    /// 一個動作的按鈕，建議的動作以強調樣式呈現
    ///
    /// - Parameter resolution: 按下後要執行的動作
    /// - Returns: 動作按鈕
    @ViewBuilder
    func resolutionButton(_ resolution: LaunchResolution) -> some View {
        let button = Button(role: resolution == .continueEmpty ? .destructive : nil) {
            store.send(.view(.resolutionTapped(resolution)))
        } label: {
            Text(reason.title(of: resolution))
                .frame(maxWidth: .infinity)
        }

        switch resolution {
        case .retry:
            button
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.retryButton)

        case .continueWithLegacyStore:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.continueButton)

        case .restoreFromSharedStore:
            button
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.restoreButton)

        case .continueEmpty:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.continueEmptyButton)
        }
    }
}

// MARK: - Computed Properties

private extension LaunchBlockView {

    /// 不能顯示主內容的原因
    var reason: LaunchBlockReason {
        store.block.reason
    }
}

// MARK: - Private Method

private extension LaunchBlockView {

    /// 依 App 語言格式化筆數
    ///
    /// - Parameter count: 筆數
    /// - Returns: 筆數文字，讀不到時為「—」
    func formatted(_ count: Int?) -> String {
        OptionalPlaceholderFormatStyle(IntegerFormatStyle<Int>.number.locale(locale)).format(count)
    }
}

// MARK: - Preview

#Preview("需要較新的版本") {
    LaunchBlockView(
        store: Store(
            initialState: LaunchBlockFeature.State(block: LaunchBlock(reason: .newerState))
        ) {
            LaunchBlockFeature()
        }
    )
}

#Preview("找不到共用資料庫") {
    LaunchBlockView(
        store: Store(
            initialState: LaunchBlockFeature.State(
                block: LaunchBlock(
                    reason: .sharedUnavailable(.fileMissing),
                    legacyOrderCount: 1_239,
                    hasFailedResolution: true
                )
            )
        ) {
            LaunchBlockFeature()
        }
    )
}

#Preview("SwiftData 沒有訂單") {
    LaunchBlockView(
        store: Store(
            initialState: LaunchBlockFeature.State(
                block: LaunchBlock(
                    reason: .legacyStoreEmpty(canRestore: true),
                    legacyOrderCount: 0,
                    sharedOrderCount: 1_240
                )
            )
        ) {
            LaunchBlockFeature()
        }
    )
}

#Preview("缺少照片") {
    LaunchBlockView(
        store: Store(
            initialState: LaunchBlockFeature.State(
                block: LaunchBlock(
                    reason: .landingFailed(
                        .photosMissing(orderIDs: ["A0001", "A0002"]),
                        attemptCount: 1
                    ),
                    legacyOrderCount: 1_240,
                    sharedOrderCount: 1_240
                )
            )
        ) {
            LaunchBlockFeature()
        }
    )
}
