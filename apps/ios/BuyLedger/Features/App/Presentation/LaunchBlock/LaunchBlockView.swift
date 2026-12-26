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

    /// 目前的字級，輔助字級時筆數的標籤與數字改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 目前場景的階段，進入背景時關閉狀態頁
    @Environment(\.scenePhase) private var scenePhase

    /// 隨 Dynamic Type 文字大小縮放的圖示大小
    @ScaledMetric private var iconSize: CGFloat = 44

    /// 提供阻擋的原因，並接收使用者選擇的 Store
    @Bindable var store: StoreOf<LaunchBlockFeature>

    // MARK: - Body

    /// 阻擋畫面的骨架：內容置中並限寬 520，放不下時可以捲動，確認以 alert、狀態頁以 sheet 呈現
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
        .sheet(
            item: $store.scope(
                \.destination?.migrationStatus,
                action: \.destination.migrationStatus
            )
        ) { statusStore in
            migrationStatusSheet(statusStore)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                store.send(.view(.sceneEnteredBackground))
            }
        }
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

            if let failureMessage {
                Text(failureMessage)
                    .blTextStyle(.footnote)
                    .foregroundStyle(BLTone.destructive.onSurface)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.failedMessage)
            }

            actionButtons
        }
    }

    /// 發生了什麼事、受影響的訂單，以及補充說明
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

            if let hint = store.block.hint {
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
            orderCountRow(reason.legacyOrdersTitle, count: store.block.legacyOrderCount)

            orderCountRow(reason.sharedOrdersTitle, count: store.block.sharedOrderCount)
        }
        .monospacedDigit()
    }

    /// 只列出這個原因可以選擇的動作；切換沒有完成時再加上狀態頁入口
    @ViewBuilder
    var actionButtons: some View {
        let resolutions = store.block.resolutions
        if !resolutions.isEmpty {
            VStack(spacing: BLSpacing.medium) {
                ForEach(resolutions, id: \.self) { resolution in
                    resolutionButton(resolution)
                }

                if case .switchAborted = reason {
                    migrationStatusButton
                }
            }
            .controlSize(.large)
        }
    }

    /// 打開資料遷移狀態頁的次要按鈕
    var migrationStatusButton: some View {
        Button {
            store.send(.view(.migrationStatusButtonTapped))
        } label: {
            Text("launch.block.button.migrationStatus")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.migrationStatusButton)
    }

    /// 以 sheet 呈現的資料遷移狀態頁
    ///
    /// - Parameter statusStore: 狀態頁的狀態與事件來源
    /// - Returns: 帶關閉按鈕的狀態頁
    func migrationStatusSheet(_ statusStore: StoreOf<MigrationStatusFeature>) -> some View {
        NavigationStack {
            MigrationStatusView(store: statusStore)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            store.send(.view(.migrationStatusCloseButtonTapped))
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .accessibilityLabel(Text("common.action.label.close"))
                        .accessibilityIdentifier(
                            BLAccessibilityID.LaunchBlock.migrationStatusCloseButton
                        )
                    }
                }
        }
    }

    /// 一個資料庫的訂單筆數，標籤與數字合併朗讀
    ///
    /// - Parameters:
    ///   - title: 資料庫的標籤
    ///   - count: 訂單筆數，讀不到時為 `nil`
    /// - Returns: 一般字級左右排列、輔助字級上下排列的一列
    func orderCountRow(_ title: LocalizedStringResource, count: Int?) -> some View {
        orderCountLayout {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(verbatim: formatted(count))
                .foregroundStyle(.blSecondaryLabel)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: formatted(count)))
    }

    /// 一個動作的按鈕，建議的動作以強調樣式呈現
    ///
    /// - Parameter resolution: 按下後要執行的動作
    /// - Returns: 動作按鈕
    @ViewBuilder
    func resolutionButton(_ resolution: LaunchResolution) -> some View {
        let isDestructive = [.recoverLegacyStore, .continueEmpty].contains(resolution)
        let button = Button(role: isDestructive ? .destructive : nil) {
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

        case .recoverLegacyStore:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.recoverButton)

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

    /// 上一次選的動作沒有執行或沒有做完的說明，沒有時為 `nil`
    var failureMessage: LocalizedStringResource? {
        if store.hasFailedUnlock {
            return "settings.preference.message.authenticationCompletedPlease"
        }
        return store.block.hasFailedResolution ? "launch.block.message.resolutionFailed" : nil
    }

    /// 訂單筆數一列的排列方式
    var orderCountLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BLSpacing.extraSmall))
            : AnyLayout(HStackLayout(spacing: BLSpacing.medium))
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

#Preview("切換沒有完成") {
    LaunchBlockView(
        store: Store(
            initialState: LaunchBlockFeature.State(
                block: LaunchBlock(
                    reason: .switchAborted(.insufficientSpace),
                    legacyOrderCount: 1_240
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
