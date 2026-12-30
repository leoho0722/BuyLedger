//
//  MigrationStatusView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import LeoKit
import SwiftUI

/// 資料遷移狀態頁：先說明資料能不能正常使用，再列出匯入、切換與退役的紀錄
struct MigrationStatusView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 顯示時間與日期使用的時區
    @Environment(\.timeZone) private var timeZone

    /// 狀態頁的模型，由打開狀態頁的一方持有
    let model: MigrationStatusModel

    // MARK: - Body

    /// 只組合狀態頁的區段與整頁修飾器
    var body: some View {
        List {
            statusSection

            recheckSection

            historySection

            countsSection

            movedAsideSection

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

    /// 目前的模式，以及資料能不能正常使用或需要處理的原因
    var statusSection: some View {
        Section {
            modeRow

            if let message = viewState.statusMessage(locale: locale) {
                Text(message)
                    .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.statusMessage)
            }
        }
    }

    /// 目前的模式，還沒收到時顯示「—」
    var modeRow: some View {
        LabeledContent("orders.list.label.status") {
            if let mode = viewState.mode {
                LKBadge(
                    text(mode.title),
                    tone: tone(for: mode),
                    showsDot: true
                )
            } else {
                modeText
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("orders.list.label.status")
        .accessibilityValue(modeText)
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.modeRow)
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

    /// 匯入、切換與退役的時間；沒有匯入完成時顯示「—」，還沒切換或退役時不列出那幾列
    var historySection: some View {
        Section("settings.migration.label.history") {
            MigrationStatisticRow(
                title: "settings.migration.label.completionTime",
                value: timeText(viewState.report?.ledger.status?.importCompletedAt)
            )
            .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.completionTimeRow)

            if let switchedAt = viewState.report?.switchedAt {
                MigrationStatisticRow(
                    title: "settings.migration.label.switchTime",
                    value: timeText(switchedAt)
                )
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.switchTimeRow)
            }

            if let retirement = viewState.report?.retirement {
                retirementRows(retirement)
            }
        }
    }

    /// 每一種紀錄在兩個資料庫的筆數，還沒匯入時顯示說明，讀不到時顯示「—」；帳本從空白開始時沒有筆數，不顯示
    @ViewBuilder
    var countsSection: some View {
        if !viewState.isStartedEmpty {
            Section {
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
            } header: {
                Text("settings.migration.label.recordCounts")
            } footer: {
                if viewState.showsImportedCounts {
                    footerText("settings.migration.message.countsAtImport")
                }
            }
        }
    }

    /// 移開保留的共用資料庫的數量與移開的時間；沒有移開過或還沒讀出時不顯示，讀不到時數量顯示「—」
    @ViewBuilder
    var movedAsideSection: some View {
        if viewState.showsMovedAsideLedgers {
            let ledgers = viewState.report?.movedAsideLedgers
            Section {
                MigrationStatisticRow(
                    title: "settings.migration.label.movedAsideCount",
                    value: countText(ledgers?.count)
                )
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.movedAsideCountRow)

                // 讀不出時間的可能不只一份，以順序識別
                ForEach(Array((ledgers ?? []).enumerated()), id: \.offset) { _, ledger in
                    MigrationStatisticRow(
                        title: "settings.migration.label.movedAsideTime",
                        value: timeText(ledger.movedAt)
                    )
                }
            } header: {
                Text("settings.migration.label.movedAsideLedgers")
            } footer: {
                footerText("settings.migration.message.movedAsideKept")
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

    /// SwiftData 退役的時間，以及它的資料截至哪一天
    ///
    /// - Parameter retirement: 退役的紀錄
    /// - Returns: 兩列時間
    @ViewBuilder
    func retirementRows(_ retirement: LegacyStoreRetirement) -> some View {
        MigrationStatisticRow(
            title: "settings.migration.label.retirementTime",
            value: timeText(retirement.retiredAt)
        )
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.retirementTimeRow)

        MigrationStatisticRow(
            title: "settings.migration.label.dataThrough",
            value: retirement.dataThrough.date.formatted(
                .gregorianLongDate(timeZone: timeZone, locale: locale)
            )
        )
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.dataThroughRow)
    }

    /// 區段沒有可以列出的項目時的文字
    ///
    /// - Parameter text: 要顯示的文字
    /// - Returns: 次要色的文字
    func placeholderText(_ text: Text) -> some View {
        text
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 區段下方的說明
    ///
    /// - Parameter message: 要顯示的文字資源
    /// - Returns: 次要色的小字
    func footerText(_ message: LocalizedStringResource) -> some View {
        Text(message)
            .font(LKFont.footnote)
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

    /// 取得遷移模式對應的 `LKBadgeTone`
    ///
    /// - Parameter mode: 遷移模式
    /// - Returns: 狀態標記使用的語意色調
    func tone(for mode: MigrationMode) -> LKBadgeTone {
        switch mode {
        case .notImported:
            .neutral

        case .importing:
            .brand

        case .sharedPrimary:
            .success

        case .needsAttention:
            .warning
        }
    }

    /// 依 App 語言與裝置時區格式化時間
    ///
    /// - Parameter time: 要顯示的時間
    /// - Returns: 完整時間文字，沒有值時為「—」
    func timeText(_ time: EpochMilliseconds?) -> String {
        OptionalPlaceholderFormatStyle(.fullTimestamp(timeZone: timeZone, locale: locale))
            .format(time?.date)
    }

    /// 依 App 語言格式化數量
    ///
    /// - Parameter count: 要顯示的數量
    /// - Returns: 數量文字，沒有值時為「—」
    func countText(_ count: Int?) -> String {
        OptionalPlaceholderFormatStyle(IntegerFormatStyle<Int>.number.locale(locale)).format(count)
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
