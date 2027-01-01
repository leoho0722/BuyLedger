//
//  SnapshotMigrationStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `MigrationStatusView` 的快照測試，涵蓋各種狀態、讀不到共用資料庫與移開保留的共用資料庫的淺色與深色外觀
@MainActor
struct SnapshotMigrationStatusTests {

    // spectra-scenario: migration-diagnostics / A legacy store waiting for import
    // spectra-scenario: migration-diagnostics / After the retirement
    /// 驗證狀態頁在每一種狀態與外觀下的內容，畫面符合基準圖
    ///
    /// - Note: 使用內容固定的模型，畫面不會送出任何 Service 呼叫
    /// - Note: 時區固定為 UTC，時間與日期不受執行環境影響
    /// - Note: 高度加到 1800 露出全部列
    /// - Parameters:
    ///   - example: 要拍攝的狀態
    ///   - style: 淺色或深色外觀
    @Test(arguments: Example.all, [UIUserInterfaceStyle.light, .dark])
    func migrationStatusView_各種狀態_顯示對應內容(
        example: Example,
        style: UIUserInterfaceStyle
    ) {
        // Given
        let viewState = example.viewState

        // When
        let view = NavigationStack {
            MigrationStatusView(model: MigrationStatusModel(fixed: viewState))
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.timeZone, .gmt)
            .frame(width: 393, height: 1_800)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: style)),
            named: "\(example.name)-\(style == .dark ? "dark" : "light")"
        )
    }

    /// 驗證英文在最大輔助字級時，需要處理與切換之後的整個狀態頁完整換行
    ///
    /// - Note: 高度加到 7000 露出全部列
    /// - Parameter example: 要拍攝的狀態
    @Test(arguments: [Example.needsAttention, .switchedWithMovedAsideLedgers])
    func migrationStatusView_英文最大字級_內容完整換行(example: Example) {
        // Given
        let viewState = example.viewState

        // When
        let view = NavigationStack {
            MigrationStatusView(model: MigrationStatusModel(fixed: viewState))
        }
            .environment(\.locale, AppLanguage.english.locale)
            .environment(\.timeZone, .gmt)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 393, height: 7_000)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light)),
            named: example.name
        )
    }

    /// 驗證英文在最大輔助字級時，兩個筆數上下排列並完整換行
    ///
    /// - Note: 連續放三列：同一個清單裡，只有部分的列會被截斷
    @Test
    func migrationCountRow_英文最大字級_筆數完整換行() {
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
    @Test
    func migrationStatisticRow_英文最大字級_內容完整換行() {
        // When
        let view = List {
            MigrationStatisticRow(
                title: "settings.migration.label.completionTime",
                value: "2027/01/08 09:30:15"
            )
            MigrationStatisticRow(
                title: "settings.migration.label.retirementTime",
                value: "2027/01/08 09:30:15"
            )
            MigrationStatisticRow(
                title: "settings.migration.label.dataThrough",
                value: "September 28, 2027"
            )
        }
            .environment(\.locale, AppLanguage.english.locale)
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
    struct Example: CustomTestStringConvertible, Sendable {

        /// 連續失敗後需要處理，並列出問題
        static let needsAttention = Self(
            name: "needsAttention",
            viewState: ExampleContent().makeViewState(
                mode: .needsAttention(.repeatedFailures),
                ledger: .readable(
                    SharedLedgerStatus(
                        importCompletedAt: nil,
                        lastImportOutcome: .anomaliesFound,
                        consecutiveImportFailures: 3,
                        switchedAt: nil,
                        landedAt: nil,
                        recordCounts: ExampleContent().recordCounts.mapValues { _ in 0 },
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
        )

        /// 切換之後，還有移開保留的共用資料庫
        static let switchedWithMovedAsideLedgers = Self(
            name: "switchedWithMovedAsideLedgers",
            viewState: ExampleContent().makeSwitchedViewState(
                ledger: ExampleContent().makeImportedStatus(),
                movedAsideLedgers: [
                    MovedAsideLedger(
                        movedAt: EpochMilliseconds(MigrationTestValues().nextDayTime)
                    ),
                    MovedAsideLedger(movedAt: nil),
                ]
            )
        )

        /// 所有要拍攝的狀態
        static let all: [Example] = [
            // 還沒匯入
            Self(
                name: "notImported",
                viewState: ExampleContent().makeViewState(mode: .notImported, ledger: .missing)
            ),
            // 正在匯入
            Self(
                name: "importing",
                viewState: MigrationStatusViewState(mode: .importing, report: nil)
            ),
            needsAttention,
            // 讀不到共用資料庫，需要處理
            Self(
                name: "unreadable",
                viewState: ExampleContent().makeViewState(
                    mode: .needsAttention(.sharedLedgerUnreadable),
                    ledger: .unopenable
                )
            ),
            // 沒有切換到共用資料庫，需要處理
            Self(
                name: "switchAborted",
                viewState: ExampleContent().makeViewState(
                    mode: .needsAttention(.switchAborted),
                    ledger: .readable(
                        ExampleContent().makeImportedStatus(
                            issues: [MigrationIssue(.primarySwitchAborted, detail: "notEqual")]
                        )
                    )
                )
            ),
            // 已經切換到共用資料庫，舊資料也停止更新
            Self(
                name: "switched",
                viewState: ExampleContent().makeSwitchedViewState(
                    ledger: ExampleContent().makeImportedStatus()
                )
            ),
            switchedWithMovedAsideLedgers,
            // 沒有匯入舊資料，帳本從空白開始
            Self(
                name: "startedEmpty",
                viewState: ExampleContent().makeSwitchedViewState(
                    ledger: ExampleContent().makeStatus(importCompletedAt: nil)
                )
            ),
        ]

        /// 基準圖檔名使用的名稱
        let name: String

        /// 狀態頁的內容
        let viewState: MigrationStatusViewState

        /// 顯示在測試結果裡的狀態名稱
        var testDescription: String {
            name
        }
    }

    /// 組出 `Example` 使用的狀態頁內容；`Example` 的清單在實例存在之前就要用到，所以不能是它自己的方法
    struct ExampleContent {

        /// 每一種紀錄的筆數
        let recordCounts: [DatasetEntity: Int] = [
            .category: 30,
            .paymentMethod: 6,
            .orderSource: 2,
            .reconciliationStatus: 3,
            .feeItem: 4,
            .campaign: 12,
            .campaignReminderLink: 5,
            .order: 1_239,
        ]

        /// 建立讀出內容之後的畫面值
        ///
        /// - Parameters:
        ///   - mode: 引擎的模式
        ///   - ledger: 共用資料庫的讀取結果
        /// - Returns: 狀態頁的內容
        func makeViewState(
            mode: MigrationMode,
            ledger: SharedLedgerAccess
        ) -> MigrationStatusViewState {
            MigrationStatusViewState(
                mode: mode,
                report: MigrationReport(legacyRecordCounts: recordCounts, ledger: ledger)
            )
        }

        /// 建立已經切換並退役的畫面值，這次啟動沒有開啟 SwiftData
        ///
        /// - Parameters:
        ///   - ledger: 共用資料庫的遷移狀態
        ///   - movedAsideLedgers: 移開保留的共用資料庫
        /// - Returns: 狀態頁的內容
        func makeSwitchedViewState(
            ledger: SharedLedgerStatus,
            movedAsideLedgers: [MovedAsideLedger] = []
        ) -> MigrationStatusViewState {
            MigrationStatusViewState(
                mode: .sharedPrimary,
                report: MigrationReport(
                    legacyRecordCounts: nil,
                    ledger: .readable(ledger),
                    switchedAt: EpochMilliseconds(MigrationTestValues().switchTime),
                    retirement: LegacyStoreRetirement(
                        stoppedAt: EpochMilliseconds(MigrationTestValues().nextDayTime),
                        dataThrough: EpochMilliseconds(MigrationTestValues().switchTime)
                    ),
                    movedAsideLedgers: movedAsideLedgers
                )
            )
        }

        /// 建立匯入完成的共用資料庫狀態
        ///
        /// - Parameter issues: 記錄過的問題
        /// - Returns: 共用資料庫的遷移狀態
        func makeImportedStatus(
            issues: [MigrationIssue] = []
        ) -> SharedLedgerStatus {
            makeStatus(
                importCompletedAt: EpochMilliseconds(MigrationTestValues().launchTime),
                issues: issues
            )
        }

        /// 建立沒有失敗過的共用資料庫狀態
        ///
        /// - Parameters:
        ///   - importCompletedAt: 匯入完成的時間，沒有匯入過時為 `nil`
        ///   - issues: 記錄過的問題
        /// - Returns: 共用資料庫的遷移狀態
        func makeStatus(
            importCompletedAt: EpochMilliseconds?,
            issues: [MigrationIssue] = []
        ) -> SharedLedgerStatus {
            SharedLedgerStatus(
                importCompletedAt: importCompletedAt,
                lastImportOutcome: importCompletedAt == nil ? nil : .completed,
                consecutiveImportFailures: 0,
                switchedAt: nil,
                landedAt: nil,
                recordCounts: recordCounts,
                issues: issues,
                importedRecordCounts: importCompletedAt == nil ? nil : recordCounts
            )
        }
    }
}
