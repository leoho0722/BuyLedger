//
//  MigrationStatusView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import SwiftUI

/// 資料遷移狀態頁：狀態、兩個資料庫的筆數、問題清單與重新檢查
struct MigrationStatusView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 顯示完成時間使用的時區
    @Environment(\.timeZone) private var timeZone

    /// 狀態頁的狀態與事件來源
    let store: StoreOf<MigrationStatusFeature>

    // MARK: - Body

    /// 只組合狀態頁的區段與整頁修飾器
    var body: some View {
        List {
            statusSection

            recheckSection

            countsSection

            issuesSection
        }
        .blReadableScrollContent(.form)
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.root)
        .navigationTitle(Text("settings.migration.label.dataMigration"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // task-finish-exempt: 只在狀態頁顯示期間接收模式，離開時取消不影響遷移
            await store.send(.view(.task)).finish()
        }
    }
}

// MARK: - Private Views

private extension MigrationStatusView {

    /// 目前的模式、需要處理的原因、失敗次數與完成時間
    var statusSection: some View {
        Section {
            modeRow

            if let reason = store.mode?.attentionReason {
                Text(reason.message)
                    .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.attentionMessage)
            }

            failureCountRow

            completionTimeRow
        } footer: {
            Text("settings.migration.message.purpose")
                .blTextStyle(.footnote)
                .foregroundStyle(.blSecondaryLabel)
        }
    }

    /// 目前的模式，還沒收到時顯示「—」
    var modeRow: some View {
        LabeledContent("orders.list.label.status") {
            if let mode = store.mode {
                BLStatusPill(mode.title, tone: MigrationModeStyle.tone(for: mode))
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
        if store.mode == .notImported,
           let failureCount = store.report?.ledger.status?.consecutiveImportFailures,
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
        LabeledContent(
            "settings.migration.label.completionTime",
            value: completionTimeText
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(completionTimeText)
        .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.completionTimeRow)
    }

    /// 需要處理時的重新檢查按鈕
    @ViewBuilder
    var recheckSection: some View {
        if store.mode?.attentionReason != nil {
            Section {
                Button("settings.migration.button.recheck") {
                    store.send(.view(.recheckButtonTapped))
                }
                .accessibilityIdentifier(BLAccessibilityID.MigrationStatus.recheckButton)
            }
        }
    }

    /// 每一種紀錄在兩個資料庫的筆數，還沒匯入時顯示說明，讀不到時顯示「—」
    var countsSection: some View {
        Section("settings.migration.label.recordCounts") {
            switch store.countsContent {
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
            switch store.issuesContent {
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
            .foregroundStyle(.blSecondaryLabel)
    }
}

// MARK: - Computed Properties

private extension MigrationStatusView {

    /// 目前模式的朗讀文字，還沒收到時為「—」
    var modeText: Text {
        store.mode.map { Text($0.title) } ?? unavailableText
    }

    /// 讀不到內容時的文字
    var unavailableText: Text {
        Text(verbatim: "—")
    }

    /// 匯入完成的時間文字，沒有完成時為「—」
    var completionTimeText: String {
        OptionalPlaceholderFormatStyle(.fullTimestamp(timeZone: timeZone, locale: locale))
            .format(store.report?.ledger.status?.importCompletedAt?.date)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        MigrationStatusView(
            store: Store(initialState: MigrationStatusFeature.State()) {
                MigrationStatusFeature()
            }
        )
    }
}
