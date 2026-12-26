//
//  MigrationStatusView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import LeoKit
import SwiftUI

/// 資料遷移狀態頁：狀態、使用中的資料庫、雙重儲存與公式對照的統計、兩個資料庫的筆數與問題清單
struct MigrationStatusView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 顯示完成時間使用的時區
    @Environment(\.timeZone) private var timeZone

    /// 狀態頁的模型，由打開狀態頁的一方持有
    let model: MigrationStatusModel

    // MARK: - Body

    /// 只組合狀態頁的區段與整頁修飾器
    var body: some View {
        List {
            statusSection

            recheckSection

            primaryStoreSection

            missingPhotosSection

            shadowSection

            alignmentSection

            formulaSection

            countsSection

            issuesSection
        }
        .blReadableScrollContent(.form)
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.root)
        .navigationTitle(Text("settings.migration.label.dataMigration"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.observe()
        }
    }
}

// MARK: - Private Views

private extension MigrationStatusView {

    /// 目前的模式、需要處理的原因、失敗次數與完成時間
    var statusSection: some View {
        Section {
            modeRow

            if let message = viewState.attentionMessage(locale: locale) {
                Text(message)
                    .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.attentionMessage)
            }

            failureCountRow

            completionTimeRow
        } footer: {
            if let primaryStore = viewState.primaryStore {
                Text(primaryStore.purposeMessage(isDualSaving: viewState.isDualSaving))
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }

    /// 目前的模式，還沒收到時顯示「—」
    var modeRow: some View {
        LabeledContent("orders.list.label.status") {
            if let mode = viewState.mode {
                LKBadge(
                    text(mode.title),
                    tone: MigrationModeStyle.tone(for: mode),
                    showsDot: true
                )
            } else {
                modeText
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(modeText)
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.modeRow)
    }

    /// 還會自動重試時，說明已經失敗幾次
    @ViewBuilder
    var failureCountRow: some View {
        if viewState.mode == .notImported,
           let failureCount = viewState.report?.ledger.status?.consecutiveImportFailures,
           failureCount > 0 {
            Text(
                LocalizedStringResource(
                    "settings.migration.message.failureCount",
                    defaultValue: "\(failureCount)"
                )
            )
        }
    }

    /// 匯入完成的時間，沒有完成時顯示「—」
    var completionTimeRow: some View {
        MigrationStatisticRow(
            title: "settings.migration.label.completionTime",
            value: timeText(viewState.report?.ledger.status?.importCompletedAt)
        )
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.completionTimeRow)
    }

    /// 需要處理時的重新檢查按鈕，重新檢查不會有作用時不顯示
    @ViewBuilder
    var recheckSection: some View {
        if viewState.isRecheckAvailable {
            Section {
                Button("settings.migration.button.recheck") {
                    model.recheck()
                }
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.recheckButton)
            }
        }
    }

    /// 使用中的資料庫、切換與寫回的狀況，以及能不能換回前一個版本；還沒讀出時不顯示
    @ViewBuilder
    var primaryStoreSection: some View {
        if let primary = viewState.report?.primary {
            Section {
                MigrationStatisticRow(
                    title: "settings.migration.label.primaryStore",
                    value: text(primary.store.title)
                )
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.primaryStoreRow)

                if let writeBackTitle = primary.writeBackTitle {
                    MigrationStatisticRow(
                        title: "settings.migration.label.switchTime",
                        value: timeText(primary.switchedAt)
                    )
                    .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.switchTimeRow)

                    MigrationStatisticRow(
                        title: "settings.migration.label.writeBack",
                        value: text(writeBackTitle)
                    )
                    .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.writeBackRow)
                }

                MigrationStatisticRow(
                    title: "settings.migration.label.rollback",
                    value: text(primary.rollbackTitle)
                )
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.rollbackRow)
            } header: {
                Text("settings.migration.label.database")
            } footer: {
                Text(
                    primary.rollbackMessage(
                        hasMissingPhotos: !viewState.orderIDsMissingPhotos.isEmpty
                    )
                )
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }

    /// 有照片在兩個資料庫都找不到的訂單，沒有時不顯示
    @ViewBuilder
    var missingPhotosSection: some View {
        if !viewState.orderIDsMissingPhotos.isEmpty {
            Section("settings.migration.label.ordersMissingPhotos") {
                ForEach(viewState.orderIDsMissingPhotos, id: \.self) { orderID in
                    Text(verbatim: orderID)
                }
            }
        }
    }

    /// 雙重儲存與比對的統計，還沒開始時不顯示
    @ViewBuilder
    var shadowSection: some View {
        if let shadow = viewState.shadow {
            Section {
                MigrationStatisticRow(
                    title: "settings.migration.label.startTime",
                    value: timeText(shadow.startedAt)
                )

                MigrationStatisticRow(
                    title: "settings.migration.label.dayCount",
                    value: countText(viewState.shadowDayCount)
                )

                MigrationStatisticRow(
                    title: "settings.migration.label.writeCount",
                    value: countText(shadow.writeCount)
                )
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.writeCountRow)

                comparisonRows(shadow)

                Button("settings.migration.button.compareNow") {
                    model.compareStores()
                }
                .disabled(!viewState.isCheckAvailable)
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.compareButton)
            } header: {
                Text("settings.migration.label.dualSaving")
            } footer: {
                if viewState.isDualSaving, let primaryStore = viewState.primaryStore {
                    Text(primaryStore.dualSavingMessage)
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                }
            }
        }
    }

    /// 比對的次數與最後一次的結果
    ///
    /// - Parameter shadow: 雙重儲存與比對的統計
    /// - Returns: 每一項統計各一列
    @ViewBuilder
    func comparisonRows(_ shadow: ShadowStatistics) -> some View {
        MigrationStatisticRow(
            title: "settings.migration.label.comparisonCount",
            value: countText(shadow.checkCount)
        )
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.comparisonCountRow)

        MigrationStatisticRow(
            title: "settings.migration.label.mismatchCount",
            value: countText(shadow.mismatchCount)
        )

        MigrationStatisticRow(
            title: "settings.migration.label.lostWriteCount",
            value: countText(shadow.queueLostCount)
        )

        MigrationStatisticRow(
            title: "settings.migration.label.lastComparisonTime",
            value: timeText(shadow.lastCheckAt)
        )

        MigrationStatisticRow(
            title: "settings.migration.label.lastComparisonResult",
            value: outcomeText(shadow.lastCheckOutcome)
        )
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.comparisonResultRow)
    }

    /// 最近一次以共用資料庫更新 SwiftData 的結果，沒有更新過時不顯示
    @ViewBuilder
    var alignmentSection: some View {
        if let alignment = viewState.lastAlignment {
            Section {
                MigrationStatisticRow(
                    title: "settings.migration.label.completionTime",
                    value: timeText(alignment.completedAt)
                )

                MigrationStatisticRow(
                    title: "settings.migration.label.insertedCount",
                    value: countText(alignment.counts.insertedCount)
                )

                MigrationStatisticRow(
                    title: "settings.migration.label.updatedCount",
                    value: countText(alignment.counts.updatedCount)
                )

                MigrationStatisticRow(
                    title: "settings.migration.label.removedCount",
                    value: countText(alignment.counts.removedCount)
                )

                if alignment.counts.removedCount > 0 {
                    MigrationStatisticRow(
                        title: "settings.migration.label.alignmentBackup",
                        value: alignment.backupName
                    )
                }
            } header: {
                Text("settings.migration.label.lastAlignment")
            } footer: {
                if alignment.counts.removedCount > 0 {
                    Text("settings.migration.message.removedRecords")
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                }
            }
        }
    }

    /// 公式對照的統計，雙重儲存開始之後才顯示
    @ViewBuilder
    var formulaSection: some View {
        if let formula = viewState.formula {
            Section {
                MigrationStatisticRow(
                    title: "settings.migration.label.formulaCheckCount",
                    value: countText(formula.checkCount)
                )
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.formulaCheckCountRow)

                MigrationStatisticRow(
                    title: "settings.migration.label.mismatchCount",
                    value: countText(formula.mismatchCount)
                )

                MigrationStatisticRow(
                    title: "settings.migration.label.lastFormulaCheckTime",
                    value: timeText(formula.lastCheckAt)
                )

                Button("settings.migration.button.checkFormulas") {
                    model.checkFormulas()
                }
                .disabled(!viewState.isCheckAvailable)
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.checkFormulasButton)
            } header: {
                Text("settings.migration.label.formulaCheck")
            } footer: {
                Text("settings.migration.message.formulaCheck")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }

    /// 每一種紀錄在兩個資料庫的筆數，還沒匯入時顯示說明，讀不到時顯示「—」
    var countsSection: some View {
        Section("settings.migration.label.recordCounts") {
            switch viewState.countsContent {
            case .unavailable:
                placeholderText(unavailableText)

            case .empty:
                placeholderText(Text("settings.migration.message.noCounts"))

            case .items(let counts):
                ForEach(counts, id: \.entity) { count in
                    MigrationCountRow(
                        entity: count.entity,
                        legacyCount: count.legacyCount,
                        sharedCount: count.sharedCount
                    )
                    .accessibilityIdentifier(
                        BLAccessibilityID.MigrationStatus.countRow(count.entity.rawValue)
                    )
                }
            }
        }
    }

    /// 記錄過的問題，沒有時顯示說明，讀不到時顯示「—」
    var issuesSection: some View {
        Section("settings.migration.label.issues") {
            switch viewState.issuesContent {
            case .unavailable:
                placeholderText(unavailableText)

            case .empty:
                placeholderText(Text("settings.migration.message.noIssues"))

            case .items(let issues):
                // 問題只會往後增加，也可能有內容相同的，以順序識別
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    MigrationIssueRow(issue: issue)
                }
            }
        }
    }

    /// 區段沒有可以列出的項目時的文字
    ///
    /// - Parameter text: 要顯示的文字
    /// - Returns: 次要色的文字
    func placeholderText(_ text: Text) -> some View {
        text
            .foregroundStyle(LKColor.textSecondary)
    }
}

// MARK: - Computed Properties

private extension MigrationStatusView {

    /// 模型目前的值
    var viewState: MigrationStatusViewState {
        model.viewState
    }

    /// 目前模式的朗讀文字，還沒收到時為「—」
    var modeText: Text {
        viewState.mode.map { Text($0.title) } ?? unavailableText
    }

    /// 讀不到內容時的文字
    var unavailableText: Text {
        Text(verbatim: "—")
    }
}

// MARK: - Private Method

private extension MigrationStatusView {

    /// 依 App 語言與裝置時區格式化時間
    ///
    /// - Parameter time: 要顯示的時間
    /// - Returns: 完整時間文字，沒有值時為「—」
    func timeText(_ time: EpochMilliseconds?) -> String {
        OptionalPlaceholderFormatStyle(.fullTimestamp(timeZone: timeZone, locale: locale))
            .format(time?.date)
    }

    /// 依 App 語言格式化次數或筆數
    ///
    /// - Parameter count: 要顯示的數字
    /// - Returns: 數字文字，沒有值時為「—」
    func countText(_ count: Int?) -> String {
        OptionalPlaceholderFormatStyle(IntegerFormatStyle<Int>.number.locale(locale)).format(count)
    }

    /// 以 App 語言說明比對的結果
    ///
    /// - Parameter outcome: 最後一次比對的結果
    /// - Returns: 結果文字，沒有比對過時為「—」
    func outcomeText(_ outcome: ComparisonOutcome?) -> String {
        outcome.map { text($0.title) } ?? "—"
    }

    /// 取得 App 語言的文字
    ///
    /// - Parameter resource: 要顯示的文字資源
    /// - Returns: App 語言的文字
    func text(_ resource: LocalizedStringResource) -> String {
        AppLanguage.resolve(resource, locale: locale)
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    NavigationStack {
        MigrationStatusView(model: MigrationStatusModel(fixed: MigrationStatusViewState()))
    }
}

#endif
