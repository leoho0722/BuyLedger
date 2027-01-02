//
//  LaunchBlockView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 資料遷移不能讓主內容出現時顯示的阻擋畫面
struct LaunchBlockView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 顯示舊資料截至哪一天使用的時區
    @Environment(\.timeZone) private var timeZone

    /// 目前的字級，輔助字級時筆數的標籤與數字改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 隨 Dynamic Type 文字大小縮放的圖示大小
    @ScaledMetric private var iconSize: CGFloat = LKSize.controlHMd

    /// 不能顯示主內容的原因，以及正在呈現的確認視窗或狀態頁
    let viewState: LaunchBlockViewState

    /// 建立資料遷移狀態頁的模型，每次打開各用一個
    let makeMigrationStatusModel: MakeMigrationStatusModel

    /// 把使用者的操作交給 App 層級的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.session.AppSessionIntent) -> Void

    // MARK: - Body

    /// 阻擋畫面的骨架：內容置中並限寬 520，放不下時可以捲動，確認以 alert、狀態頁以 sheet 呈現
    var body: some View {
        ScrollView {
            content
                .padding(LKSpacing.spacing32)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(LKColor.bgCanvas)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.root)
        .alert(
            confirmationTitle,
            isPresented: isConfirmationPresented,
            presenting: viewState.confirmation
        ) { resolution in
            confirmationButtons(for: resolution)
        } message: { resolution in
            confirmationMessage(for: resolution)
        }
        .sheet(isPresented: isMigrationStatusPresented) {
            LaunchMigrationStatusSheet(
                model: makeMigrationStatusModel(reason),
                onClose: { send(AppSessionIntent.MigrationStatusClosed.shared) }
            )
        }
    }
}

// MARK: - Private Views

private extension LaunchBlockView {

    /// 圖示、標題、說明與可以選擇的動作
    var content: some View {
        VStack(spacing: LKSpacing.spacing24) {
            Image(systemName: reason.iconName)
                .font(.system(size: iconSize))
                .foregroundStyle(LKColor.warning)
                .accessibilityHidden(true)

            Text(reason.title)
                .font(LKFont.title2.weight(.bold))
                .foregroundStyle(LKColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            explanation

            if reason.showsOrderCounts {
                orderCounts
            }

            if let failureMessage {
                VStack(spacing: LKSpacing.spacing4) {
                    Text(failureMessage)
                        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.failedMessage)

                    if let failureDetail {
                        Text(verbatim: failureDetail)
                    }
                }
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.dangerInk)
                .multilineTextAlignment(.center)
            }

            actionButtons
        }
    }

    /// 發生了什麼事，以及補充說明
    var explanation: some View {
        VStack(spacing: LKSpacing.spacing12) {
            Text(reason.message(locale: locale))

            if let hint = viewState.block.hint(locale: locale, timeZone: timeZone) {
                Text(hint)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
        .foregroundStyle(LKColor.textPrimary)
        .multilineTextAlignment(.center)
    }

    /// 資料庫的訂單筆數，讀不到的顯示「—」；沒有 SwiftData 或它已經退役時，只有共用資料庫
    var orderCounts: some View {
        VStack(spacing: LKSpacing.spacing8) {
            if viewState.block.showsLegacyOrderCount {
                orderCountRow(reason.legacyOrdersTitle, count: viewState.block.legacyOrderCount)
            }

            orderCountRow(reason.sharedOrdersTitle, count: viewState.block.sharedOrderCount)
        }
        .foregroundStyle(LKColor.textPrimary)
        .monospacedDigit()
    }

    /// 只列出這個原因可以選擇的動作；遷移還沒完成時再加上狀態頁入口
    @ViewBuilder
    var actionButtons: some View {
        let resolutions = viewState.block.resolutions
        if !resolutions.isEmpty {
            VStack(spacing: LKSpacing.spacing12) {
                ForEach(resolutions, id: \.self) { resolution in
                    resolutionButton(resolution)
                }

                if reason.offersMigrationStatus {
                    migrationStatusButton
                }
            }
            .controlSize(.large)
            // 文字換成多行時，膠囊形的圓角會貼到第一行與最後一行
            .buttonBorderShape(dynamicTypeSize.isAccessibilitySize ? .roundedRectangle : .automatic)
        }
    }

    /// 打開資料遷移狀態頁的次要按鈕
    var migrationStatusButton: some View {
        Button {
            send(AppSessionIntent.MigrationStatusRequested.shared)
        } label: {
            Text("launch.block.button.migrationStatus")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.migrationStatusButton)
    }

    /// 確認視窗的執行與取消按鈕；關閉由 `isConfirmationPresented` 送出
    ///
    /// - Parameter resolution: 等使用者確認的動作
    /// - Returns: 兩個按鈕
    @ViewBuilder
    func confirmationButtons(for resolution: LaunchResolution) -> some View {
        Button(role: resolution.isDestructive ? .destructive : nil) {
            send(AppSessionIntent.ResolutionConfirmed.shared)
        } label: {
            Text(viewState.block.confirmationActionTitle(for: resolution))
        }

        Button("common.action.cancel", role: .cancel) {}
    }

    /// 確認視窗的說明：接下來會發生什麼事，以及哪些檔案會留著
    ///
    /// - Parameter resolution: 等使用者確認的動作
    /// - Returns: 說明，不需要確認的動作沒有內容
    @ViewBuilder
    func confirmationMessage(for resolution: LaunchResolution) -> some View {
        let message = viewState.block.confirmationMessage(
            for: resolution,
            locale: locale,
            timeZone: timeZone
        )
        if let message {
            Text(message)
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
                .foregroundStyle(LKColor.textSecondary)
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
        let button = Button(role: resolution.isDestructive ? .destructive : nil) {
            send(AppSessionIntent.ResolutionSelected(code: resolution.rawValue))
        } label: {
            Text(viewState.block.title(of: resolution, locale: locale, timeZone: timeZone))
                .frame(maxWidth: .infinity)
        }

        switch resolution {
        case .retry:
            button
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.retryButton)

        case .continueWithLocalData:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.continueButton)

        case .moveSharedLedgerAside:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.moveAsideButton)

        case .recoverLegacyStore:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.recoverButton)

        case .restoreFromSharedLedger:
            button
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.restoreButton)

        case .startEmpty:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.startEmptyButton)

        case .importRetiredStore:
            button
                .buttonStyle(.bordered)
                .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.importRetiredButton)
        }
    }
}

// MARK: - Nested Types

extension LaunchBlockView {

    /// 建立資料遷移狀態頁的模型
    ///
    /// - Parameter blockReason: 目前的阻擋原因
    /// - Returns: 還沒開始接收狀態的模型
    typealias MakeMigrationStatusModel = @MainActor (
        _ blockReason: LaunchBlockReason
    ) -> MigrationStatusModel
}

private extension LaunchBlockView {

    /// App 層級共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent
}

// MARK: - Computed Properties

private extension LaunchBlockView {

    /// 不能顯示主內容的原因
    var reason: LaunchBlockReason {
        viewState.block.reason
    }

    /// 確認視窗的標題；沒有在詢問時不會呈現，回傳空白
    var confirmationTitle: Text {
        guard let resolution = viewState.confirmation else {
            return Text(verbatim: "")
        }
        return Text(
            viewState.block.confirmationTitle(
                for: resolution,
                locale: locale,
                timeZone: timeZone
            )
        )
    }

    /// 確認視窗的呈現綁定；關閉時送出取消，已經確認時共用 Store 沒有在詢問，不會有影響
    var isConfirmationPresented: Binding<Bool> {
        Binding {
            viewState.confirmation != nil
        } set: { isPresented in
            guard !isPresented else {
                return
            }
            send(AppSessionIntent.ConfirmationCancelled.shared)
        }
    }

    /// 資料遷移狀態頁的呈現綁定；往下滑關閉時告知共用 Store
    var isMigrationStatusPresented: Binding<Bool> {
        Binding {
            viewState.isMigrationStatusPresented
        } set: { isPresented in
            guard !isPresented else {
                return
            }
            send(AppSessionIntent.MigrationStatusClosed.shared)
        }
    }

    /// 上一次選的動作沒有執行或沒有做完的說明，沒有時為 `nil`
    var failureMessage: LocalizedStringResource? {
        if viewState.hasFailedUnlock {
            return viewState.isScreenLockMissing
                ? "settings.preference.message.screenLockRequired"
                : "settings.preference.message.authenticationNotCompleted"
        }
        return viewState.block.hasFailedResolution || viewState.recoveryFailureReason != nil
            ? "launch.block.message.resolutionFailed"
            : nil
    }

    /// 系統提供的失敗原因，接在 `failureMessage` 之後；沒有或這次是驗證沒有通過時為 `nil`
    var failureDetail: String? {
        viewState.hasFailedUnlock ? nil : viewState.recoveryFailureReason
    }

    /// 訂單筆數一列的排列方式
    var orderCountLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing12))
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

#if DEBUG

#Preview("需要較新的版本") {
    LaunchBlockView(
        viewState: LaunchBlockViewState(block: LaunchBlock(reason: .newerState)),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in }
    )
}

#Preview("找不到共用資料庫") {
    LaunchBlockView(
        viewState: LaunchBlockViewState(
            block: LaunchBlock(
                reason: .sharedUnavailable(.fileMissing),
                legacyStore: .retired(
                    dataThrough: EpochMilliseconds(1_803_859_200_000),
                    isStored: true
                ),
                hasFailedResolution: true
            )
        ),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in }
    )
}

#Preview("SwiftData 沒有訂單") {
    LaunchBlockView(
        viewState: LaunchBlockViewState(
            block: LaunchBlock(
                reason: .legacyStoreEmpty(canRestore: true),
                legacyStore: .pending(orderCount: 0),
                sharedOrderCount: 1_240
            )
        ),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in }
    )
}

#Preview("切換沒有完成") {
    LaunchBlockView(
        viewState: LaunchBlockViewState(
            block: LaunchBlock(
                reason: .switchNotCompleted(.insufficientSpace),
                legacyStore: .pending(orderCount: 1_240)
            )
        ),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in }
    )
}

#Preview("退役之後選擇怎麼開始") {
    LaunchBlockView(
        viewState: LaunchBlockViewState(
            block: LaunchBlock(
                reason: .legacyStoreRetired,
                legacyStore: .retired(
                    dataThrough: EpochMilliseconds(1_803_859_200_000),
                    isStored: true
                ),
                sharedOrderCount: 0
            )
        ),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in }
    )
}

#Preview("連續中斷而沒有訂單") {
    LaunchBlockView(
        viewState: LaunchBlockViewState(
            block: LaunchBlock(
                reason: .openingInterrupted(canMoveAside: true),
                legacyStore: .pending(orderCount: 0)
            )
        ),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in }
    )
}

#endif
