//
//  SnapshotMigrationStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `MigrationStatusView` 的快照測試，涵蓋各種狀態、統計與讀不到共用資料庫時的淺色與深色外觀
@MainActor
struct SnapshotMigrationStatusTests {

    // spectra-scenario: migration-diagnostics / Viewing the shadow period
    // spectra-scenario: migration-diagnostics / A landing that removed records
    /// 驗證狀態頁在每一種狀態與外觀下的內容，畫面符合基準圖
    ///
    /// - Note: 使用 `EmptyReducer`，畫面不會送出任何 Service 呼叫
    /// - Note: 時區固定為 UTC，完成時間不受執行環境影響
    /// - Note: 高度加到 1500 或 2700 露出全部列
    /// - Parameters:
    ///   - example: 要拍攝的狀態
    ///   - style: 淺色或深色外觀
    @Test(arguments: Example.allCases, [UIUserInterfaceStyle.light, .dark])
    func migrationStatusView_各種狀態_顯示對應內容(
        example: Example,
        style: UIUserInterfaceStyle
    ) {
        // Given
        let state = example.state

        // When
        let view = NavigationStack {
            MigrationStatusView(
                store: Store(initialState: state) {
                    EmptyReducer()
                }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.timeZone, .gmt)
            .frame(width: 393, height: example.height)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: style)),
            named: "\(example.rawValue)-\(style == .dark ? "dark" : "light")"
        )
    }

    /// 驗證英文在最大輔助字級時，兩個筆數上下排列並完整換行
    ///
    /// - Note: 連續放三列：同一個清單裡，只有部分的列會被截斷
    @Test func migrationCountRow_英文最大字級_筆數完整換行() {
        // Given
        let entities: [DatasetEntity] = [.category, .paymentMethod, .reconciliationStatus]

        // When
        let view = List {
            ForEach(entities, id: \.self) {
                MigrationCountRow(entity: $0, legacyCount: 6, sharedCount: 6)
            }
        }
            .environment(\.locale, AppLanguage.english.locale)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 393, height: 1_000)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }

    /// 驗證英文在最大輔助字級時，較長的統計內容完整換行
    @Test func migrationStatisticRow_英文最大字級_內容完整換行() {
        // Given
        let locale = AppLanguage.english.locale
        let outcome = AppLanguage.resolve(ComparisonOutcome.resultMismatched.title, locale: locale)

        // When
        let view = List {
            MigrationStatisticRow(
                title: "settings.migration.label.lastComparisonResult",
                value: outcome
            )
            MigrationStatisticRow(
                title: "settings.migration.label.lastComparisonTime",
                value: "2027/01/08 09:30:15"
            )
            MigrationStatisticRow(
                title: "settings.migration.label.alignmentBackup",
                value: "landing-20261225T093015123Z"
            )
        }
            .environment(\.locale, locale)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 393, height: 1_200)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }
}

// MARK: - Nested Types

extension SnapshotMigrationStatusTests {

    /// 要拍攝的狀態
    enum Example: String, CaseIterable, Sendable {

        /// 還沒匯入
        case notImported

        /// 正在匯入
        case importing

        /// 匯入完成，沒有問題
        case imported

        /// 雙重儲存進行 15 天，比對都相同
        case shadowing

        /// 寫回時刪除過紀錄，之後的比對有不同
        case aligned

        /// 連續失敗後需要處理，並列出問題
        case needsAttention

        /// 讀不到共用資料庫，需要處理
        case unreadable

        // MARK: - Computed Properties

        /// 露出全部列需要的高度
        var height: CGFloat {
            switch self {
            case .shadowing, .aligned:
                2_700

            case .notImported, .importing, .imported, .needsAttention, .unreadable:
                1_500
            }
        }

        /// 狀態頁的內容
        var state: MigrationStatusFeature.State {
            switch self {
            case .notImported:
                makeState(mode: .notImported, ledger: .missing)

            case .importing:
                MigrationStatusFeature.State(mode: .importing, report: nil)

            case .imported:
                makeState(
                    mode: .imported,
                    ledger: .readable(
                        SharedLedgerStatus(
                            importCompletedAt: EpochMilliseconds(MigrationTestDevice.launchTime),
                            lastImportOutcome: .completed,
                            consecutiveImportFailures: 0,
                            switchedAt: nil,
                            landedAt: nil,
                            recordCounts: recordCounts,
                            issues: []
                        )
                    )
                )

            case .shadowing:
                makeState(
                    mode: .imported,
                    ledger: .readable(
                        makeShadowingStatus(
                            shadow: ShadowStatistics(
                                startedAt: EpochMilliseconds(MigrationTestDevice.launchTime),
                                writeCount: 1_280,
                                checkCount: 40,
                                lastCheckAt: EpochMilliseconds(receivedTime),
                                lastCheckOutcome: .matched
                            )
                        )
                    )
                )

            case .aligned:
                makeState(
                    mode: .imported,
                    ledger: .readable(
                        makeShadowingStatus(
                            shadow: ShadowStatistics(
                                startedAt: EpochMilliseconds(MigrationTestDevice.launchTime),
                                writeCount: 1_280,
                                checkCount: 40,
                                mismatchCount: 2,
                                queueLostCount: 1,
                                lastCheckAt: EpochMilliseconds(receivedTime),
                                lastCheckOutcome: .mismatched
                            ),
                            lastAlignment: SharedLedgerStatus.Alignment(
                                completedAt: EpochMilliseconds(MigrationTestDevice.landingTime),
                                counts: ReverseAlignment.Counts(
                                    insertedCount: 1,
                                    updatedCount: 3,
                                    removedCount: 2
                                ),
                                backupName: "landing-20261225T093015123Z"
                            ),
                            issues: [
                                MigrationIssue(
                                    .alignmentRemoved,
                                    entity: .order,
                                    reference: "A0002"
                                ),
                                MigrationIssue(
                                    .alignmentRemoved,
                                    entity: .order,
                                    reference: "A0003"
                                ),
                                MigrationIssue(
                                    .shadowRecordMismatch,
                                    entity: .order,
                                    reference: "A0001",
                                    detail: "chargedAmount, photos"
                                ),
                                MigrationIssue(
                                    .shadowResultMismatch,
                                    detail: "mergeOrders source=succeeded shared=saveFailed "
                                        + "fields=profit,notes"
                                ),
                                MigrationIssue(.shadowResultUnknown, detail: "saveOrder"),
                            ]
                        )
                    )
                )

            case .needsAttention:
                makeState(
                    mode: .needsAttention(.repeatedFailures),
                    ledger: .readable(
                        SharedLedgerStatus(
                            importCompletedAt: nil,
                            lastImportOutcome: .anomaliesFound,
                            consecutiveImportFailures: 3,
                            switchedAt: nil,
                            landedAt: nil,
                            recordCounts: recordCounts.mapValues { _ in 0 },
                            issues: [
                                MigrationIssue(
                                    code: "duplicateOrderID",
                                    entity: "order",
                                    reference: "A0001",
                                    detail: ""
                                ),
                                MigrationIssue(
                                    code: "migrationStateMissing",
                                    entity: "",
                                    reference: "",
                                    detail: ""
                                ),
                                MigrationIssue(
                                    code: "addedByNewerVersion",
                                    entity: "category",
                                    reference: "#3",
                                    detail: ""
                                ),
                            ]
                        )
                    )
                )

            case .unreadable:
                makeState(
                    mode: .needsAttention(.sharedDatabaseUnreadable),
                    ledger: .unopenable
                )
            }
        }

        /// 收到內容的時間，在雙重儲存開始的 15 天之後
        private var receivedTime: Date {
            MigrationTestDevice.launchTime.addingTimeInterval(86_400 * 15)
        }

        /// 每一種紀錄的筆數
        private var recordCounts: [DatasetEntity: Int] {
            [
                .category: 30,
                .paymentMethod: 6,
                .orderSource: 2,
                .reconciliationStatus: 3,
                .feeItem: 4,
                .campaign: 12,
                .campaignReminderLink: 5,
                .order: 1_239,
            ]
        }

        // MARK: - Private Method

        /// 建立讀出內容之後的狀態
        ///
        /// - Parameters:
        ///   - mode: 引擎的模式
        ///   - ledger: 共用資料庫的讀取結果
        /// - Returns: 狀態頁的內容
        private func makeState(
            mode: MigrationMode,
            ledger: SharedLedgerAccess
        ) -> MigrationStatusFeature.State {
            MigrationStatusFeature.State(
                mode: mode,
                report: MigrationReport(legacyRecordCounts: recordCounts, ledger: ledger),
                receivedAt: receivedTime
            )
        }

        /// 建立匯入完成並開始雙重儲存的共用資料庫狀態
        ///
        /// - Parameters:
        ///   - shadow: 雙重儲存與比對的統計
        ///   - lastAlignment: 最近一次寫回現有資料的結果
        ///   - issues: 記錄過的問題
        /// - Returns: 共用資料庫的遷移狀態
        private func makeShadowingStatus(
            shadow: ShadowStatistics,
            lastAlignment: SharedLedgerStatus.Alignment? = nil,
            issues: [MigrationIssue] = []
        ) -> SharedLedgerStatus {
            SharedLedgerStatus(
                importCompletedAt: EpochMilliseconds(MigrationTestDevice.launchTime),
                lastImportOutcome: .completed,
                consecutiveImportFailures: 0,
                switchedAt: nil,
                landedAt: nil,
                recordCounts: recordCounts,
                issues: issues,
                shadow: shadow,
                formula: FormulaCheckStatistics(
                    checkCount: 41,
                    lastCheckAt: EpochMilliseconds(receivedTime)
                ),
                lastAlignment: lastAlignment
            )
        }
    }
}
