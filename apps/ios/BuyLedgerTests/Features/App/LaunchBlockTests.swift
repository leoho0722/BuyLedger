//
//  LaunchBlockTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LaunchBlock` 的單元測試，涵蓋 SwiftData 的各種狀況下可以選擇的動作、補充說明與確認視窗的說明
struct LaunchBlockTests {

    // MARK: - Properties

    /// 繁體中文的 `locale`
    private let locale = Locale(identifier: "zh_TW")

    /// 判定日期使用的時區
    private let timeZone = TimeZone(identifier: "Asia/Taipei") ?? .gmt

    // MARK: - Tests

    /// 驗證裝置上有還沒退役的 SwiftData 時，可以選擇的動作由原因決定
    ///
    /// - Parameter reason: 阻擋的原因
    @Test("有 SwiftData 時由原因決定可以選擇的動作", arguments: LaunchBlockReason.testCases)
    func resolutions_有SwiftData_由原因決定(reason: LaunchBlockReason) {
        // Given
        let block = LaunchBlock(reason: reason, legacyStore: .pending(orderCount: 2))

        // When
        let resolutions = block.resolutions

        // Then
        #expect(resolutions == reason.resolutions)
    }

    // spectra-scenario: primary-store-switch / A retired device without a primary shared database
    /// 驗證裝置上沒有可以匯入的 SwiftData 時不列出要用到它的動作，其他動作不變
    ///
    /// - Parameter example: 沒有 SwiftData 時的狀況與預期的動作
    @Test("沒有 SwiftData 時不列出要用到它的動作", arguments: MissingStoreExample.allCases)
    func resolutions_沒有SwiftData_不列出要用到它的動作(example: MissingStoreExample) {
        // Given
        let block = LaunchBlock(reason: example.reason, legacyStore: example.legacyStore)

        // When
        let resolutions = block.resolutions

        // Then
        #expect(resolutions == example.resolutions)
    }

    /// 驗證需要使用者確認的動作都有說明，不需要確認的沒有
    ///
    /// - Parameter resolution: 使用者可以選擇的動作
    @Test("需要確認的動作都有說明", arguments: LaunchResolution.allCases)
    func confirmationMessage_每一種動作_需要確認時才有說明(resolution: LaunchResolution) {
        // Given
        let block = LaunchBlock(reason: .legacyStoreRetired)

        // When
        let message = block.confirmationMessage(
            for: resolution,
            locale: locale,
            timeZone: timeZone
        )

        // Then
        #expect((message != nil) == resolution.needsConfirmation)
    }

    // spectra-scenario: primary-store-switch / Moving aside after confirmation
    /// 驗證移開資料庫或以裝置上的資料繼續之前，說明依原因與裝置上的資料寫出接下來會怎麼開始
    ///
    /// - Parameter example: 要確認的動作、裝置上的資料與預期的說明
    @Test("確認視窗寫出接下來會怎麼開始", arguments: ConfirmationExample.allCases)
    func confirmationMessage_裝置上的各種資料_寫出接下來怎麼開始(example: ConfirmationExample) {
        // Given
        let block = LaunchBlock(reason: example.reason, legacyStore: example.legacyStore)

        // When
        let message = block.confirmationMessage(
            for: example.resolution,
            locale: locale,
            timeZone: timeZone
        )

        // Then
        #expect(message?.key == example.messageKey)
    }

    /// 驗證沒有訂單可以匯入時，移開的按鈕寫明不還原；其他原因寫明改用新的帳本
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - titleKey: 預期的按鈕名稱
    @Test(
        "移開的按鈕依原因寫明意思",
        arguments: [
            (.legacyStoreEmpty(canRestore: true), "launch.block.button.continueEmpty"),
            (.legacyStoreEmpty(canRestore: false), "launch.block.button.continueEmpty"),
            (.sharedUnavailable(.damaged), "launch.block.button.moveAside"),
            (.openingInterrupted(canMoveAside: true), "launch.block.button.moveAside"),
        ] as [(LaunchBlockReason, String)]
    )
    func title_移開共用資料庫_依原因寫明意思(reason: LaunchBlockReason, titleKey: String) {
        // Given
        let block = LaunchBlock(reason: reason, legacyStore: .pending(orderCount: 0))

        // When
        let title = block.title(of: .moveSharedLedgerAside, locale: locale, timeZone: timeZone)

        // Then
        #expect(title.key == titleKey)
    }

    /// 驗證改用新的帳本時確認視窗有自己的標題與按鈕，其他動作的標題和按鈕相同、執行鍵寫「繼續」
    ///
    /// - Parameters:
    ///   - resolution: 等使用者確認的動作
    ///   - reason: 阻擋的原因
    ///   - titleKey: 預期的標題
    ///   - actionKey: 預期的執行按鈕
    @Test(
        "改用新的帳本時確認視窗有自己的標題與按鈕",
        arguments: [
            (
                .moveSharedLedgerAside,
                .sharedUnavailable(.damaged),
                "launch.block.label.confirmMoveAside",
                "launch.block.button.confirmMoveAside"
            ),
            (
                .moveSharedLedgerAside,
                .legacyStoreEmpty(canRestore: true),
                "launch.block.button.continueEmpty",
                "launch.block.button.confirmContinue"
            ),
            (
                .startEmpty,
                .legacyStoreRetired,
                "launch.block.button.startEmpty",
                "launch.block.button.confirmContinue"
            ),
        ] as [(LaunchResolution, LaunchBlockReason, String, String)]
    )
    func confirmationTitle_各種動作_改用新的帳本時有自己的文字(
        resolution: LaunchResolution,
        reason: LaunchBlockReason,
        titleKey: String,
        actionKey: String
    ) {
        // Given
        let block = LaunchBlock(reason: reason, legacyStore: .missing)

        // When
        let title = block.confirmationTitle(for: resolution, locale: locale, timeZone: timeZone)
        let actionTitle = block.confirmationActionTitle(for: resolution)

        // Then
        #expect(title.key == titleKey)
        #expect(actionTitle.key == actionKey)
    }

    // spectra-scenario: primary-store-switch / A retired device without a primary shared database
    /// 驗證復原畫面、按鈕與確認視窗都寫出舊資料截至哪一天，日期依時區判定
    ///
    /// - Parameters:
    ///   - identifier: 時區
    ///   - expectedDate: 預期顯示的日期
    /// - Throws: 時區不存在時丟出錯誤
    @Test(
        "寫出舊資料截至哪一天",
        arguments: [("Asia/Taipei", "2027年3月2日"), ("America/Los_Angeles", "2027年3月1日")]
    )
    func hint_舊資料還在_寫出截止的日期(identifier: String, expectedDate: String) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: identifier))
        // 2027-03-01 18:00:00 UTC
        let block = LaunchBlock(
            reason: .legacyStoreRetired,
            legacyStore: .retired(dataThrough: EpochMilliseconds(1_803_924_000_000), isStored: true)
        )

        // When
        let texts = [
            block.hint(locale: locale, timeZone: timeZone),
            block.title(of: .importRetiredStore, locale: locale, timeZone: timeZone),
            block.confirmationMessage(
                for: .importRetiredStore,
                locale: locale,
                timeZone: timeZone
            ),
        ].compactMap { resource -> String? in
            guard var resource else {
                return nil
            }
            resource.locale = locale
            return String(localized: resource)
        }

        // Then
        #expect(texts.count == 3)
        #expect(texts.allSatisfy { $0.contains(expectedDate) })
    }

    /// 驗證舊資料的檔案不在時說明沒有可以匯入的資料，不寫日期
    @Test("舊資料不在時說明沒有可以匯入的資料")
    func hint_舊資料的檔案不在_說明沒有可以匯入的資料() {
        // Given
        let block = LaunchBlock(
            reason: .legacyStoreRetired,
            legacyStore: .retired(
                dataThrough: EpochMilliseconds(1_803_924_000_000),
                isStored: false
            )
        )

        // When
        let hint = block.hint(locale: locale, timeZone: timeZone)

        // Then
        #expect(hint?.key == "launch.block.message.retiredDataMissing")
    }

    /// 驗證只有還沒退役的 SwiftData 才顯示訂單筆數，讀不到時顯示的筆數是空的
    ///
    /// - Parameters:
    ///   - legacyStore: SwiftData 的狀況
    ///   - showsCount: 預期是否顯示
    ///   - orderCount: 預期的筆數
    @Test(
        "還沒退役的 SwiftData 才顯示訂單筆數",
        arguments: [
            (.missing, false, nil),
            (.pending(orderCount: nil), true, nil),
            (.pending(orderCount: 3), true, 3),
            (.retired(dataThrough: EpochMilliseconds(1_000), isStored: true), false, nil),
        ] as [(LegacyStoreSummary, Bool, Int?)]
    )
    func legacyOrderCount_SwiftData的各種狀況_還沒退役才顯示(
        legacyStore: LegacyStoreSummary,
        showsCount: Bool,
        orderCount: Int?
    ) {
        // Given
        let block = LaunchBlock(reason: .stateFileUnwritable, legacyStore: legacyStore)

        // When
        let legacyOrderCount = block.legacyOrderCount

        // Then
        #expect(block.showsLegacyOrderCount == showsCount)
        #expect(legacyOrderCount == orderCount)
    }
}

// MARK: - Nested Types

extension LaunchBlockTests {

    /// 沒有可以匯入的 SwiftData 時的狀況
    struct MissingStoreExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的狀況
        static let allCases: [MissingStoreExample] = [
            Self(
                testDescription: "共用資料庫有完整的訂單",
                reason: .legacyStoreEmpty(canRestore: true),
                legacyStore: .missing,
                resolutions: [.restoreFromSharedLedger, .moveSharedLedgerAside]
            ),
            Self(
                testDescription: "共用資料庫的訂單不完整",
                reason: .legacyStoreEmpty(canRestore: false),
                legacyStore: .missing,
                resolutions: [.moveSharedLedgerAside]
            ),
            Self(
                testDescription: "已經退役，也讀不到退役的紀錄",
                reason: .legacyStoreRetired,
                legacyStore: .missing,
                resolutions: [.startEmpty]
            ),
            Self(
                testDescription: "已經退役，檔案不在了",
                reason: .legacyStoreRetired,
                legacyStore: .retired(dataThrough: EpochMilliseconds(1_000), isStored: false),
                resolutions: [.startEmpty]
            ),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 畫面顯示的原因
        let reason: LaunchBlockReason

        /// SwiftData 的狀況
        let legacyStore: LegacyStoreSummary

        /// 預期可以選擇的動作
        let resolutions: [LaunchResolution]
    }

    /// 說明會因為裝置上的資料而不同的確認視窗
    struct ConfirmationExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的確認視窗
        static let allCases: [ConfirmationExample] = [
            Self(
                testDescription: "移開之後由使用者選擇怎麼開始",
                resolution: .moveSharedLedgerAside,
                reason: .sharedUnavailable(.damaged),
                legacyStore: .retired(dataThrough: EpochMilliseconds(1_000), isStored: true),
                messageKey: "launch.block.message.confirmMoveAsideThenChoose"
            ),
            Self(
                testDescription: "移開之後匯入 SwiftData",
                resolution: .moveSharedLedgerAside,
                reason: .sharedUnavailable(.damaged),
                legacyStore: .pending(orderCount: nil),
                messageKey: "launch.block.message.confirmMoveAsideThenImport"
            ),
            Self(
                testDescription: "開啟時一直中斷而且讀不到 SwiftData 的筆數，移開之後匯入",
                resolution: .moveSharedLedgerAside,
                reason: .openingInterrupted(canMoveAside: true),
                legacyStore: .pending(orderCount: nil),
                messageKey: "launch.block.message.confirmMoveAsideThenImport"
            ),
            Self(
                testDescription: "SwiftData 沒有訂單，移開之後是空白的帳本",
                resolution: .moveSharedLedgerAside,
                reason: .openingInterrupted(canMoveAside: true),
                legacyStore: .pending(orderCount: 0),
                messageKey: "launch.block.message.confirmMoveAsideThenEmpty"
            ),
            Self(
                testDescription: "裝置上沒有 SwiftData，移開之後是空白的帳本",
                resolution: .moveSharedLedgerAside,
                reason: .sharedUnavailable(.damaged),
                legacyStore: .missing,
                messageKey: "launch.block.message.confirmMoveAsideThenEmpty"
            ),
            Self(
                testDescription: "不還原另一份資料，移開之後匯入沒有訂單的 SwiftData",
                resolution: .moveSharedLedgerAside,
                reason: .legacyStoreEmpty(canRestore: true),
                legacyStore: .pending(orderCount: 0),
                messageKey: "launch.block.message.confirmEmpty"
            ),
            Self(
                testDescription: "不還原另一份資料，裝置上也沒有 SwiftData",
                resolution: .moveSharedLedgerAside,
                reason: .legacyStoreEmpty(canRestore: true),
                legacyStore: .missing,
                messageKey: "launch.block.message.confirmMoveAsideThenEmpty"
            ),
            Self(
                testDescription: "讀得到共用資料庫的紀錄，由它決定使用哪一份資料",
                resolution: .continueWithLocalData,
                reason: .stateFileUnreadable(canRebuildFromLedger: true),
                legacyStore: .pending(orderCount: nil),
                messageKey: "launch.block.message.confirmRecordedData"
            ),
            Self(
                testDescription: "讀不到任何紀錄，會匯入可能不是最新的 SwiftData",
                resolution: .continueWithLocalData,
                reason: .stateFileUnreadable(canRebuildFromLedger: false),
                legacyStore: .pending(orderCount: nil),
                messageKey: "launch.block.message.confirmLegacyData"
            ),
            Self(
                testDescription: "讀不到任何紀錄，也沒有 SwiftData",
                resolution: .continueWithLocalData,
                reason: .stateFileUnreadable(canRebuildFromLedger: false),
                legacyStore: .missing,
                messageKey: "launch.block.message.confirmDeviceData"
            ),
            Self(
                testDescription: "寫不出備份，SwiftData 的內容還讀得到",
                resolution: .recoverLegacyStore,
                reason: .switchNotCompleted(.backupFailed),
                legacyStore: .pending(orderCount: 12),
                messageKey: "launch.block.message.confirmReplaceBeforeBackup"
            ),
            Self(
                testDescription: "SwiftData 的內容讀不出來",
                resolution: .recoverLegacyStore,
                reason: .switchNotCompleted(.legacyStoreUnavailable),
                legacyStore: .pending(orderCount: nil),
                messageKey: "launch.block.message.confirmReplaceUnreadable"
            ),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 使用者選擇的動作
        let resolution: LaunchResolution

        /// 畫面顯示的原因
        let reason: LaunchBlockReason

        /// SwiftData 的狀況
        let legacyStore: LegacyStoreSummary

        /// 預期的說明
        let messageKey: String
    }
}
