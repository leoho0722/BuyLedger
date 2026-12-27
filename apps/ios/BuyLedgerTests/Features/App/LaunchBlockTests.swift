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

    /// 驗證沒有訂單可以匯入時，移開的按鈕寫明不還原；其他原因寫明移開目前的帳本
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
    enum MissingStoreExample: CaseIterable, Sendable {

        /// 共用資料庫有完整的訂單
        case restorableOrders

        /// 共用資料庫的訂單不完整
        case incompleteOrders

        /// 已經退役，也讀不到退役的紀錄
        case retired

        /// 已經退役，檔案不在了
        case retiredWithoutFile

        /// 畫面顯示的原因
        var reason: LaunchBlockReason {
            switch self {
            case .restorableOrders:
                .legacyStoreEmpty(canRestore: true)

            case .incompleteOrders:
                .legacyStoreEmpty(canRestore: false)

            case .retired, .retiredWithoutFile:
                .legacyStoreRetired
            }
        }

        /// SwiftData 的狀況
        var legacyStore: LegacyStoreSummary {
            switch self {
            case .restorableOrders, .incompleteOrders, .retired:
                .missing

            case .retiredWithoutFile:
                .retired(dataThrough: EpochMilliseconds(1_000), isStored: false)
            }
        }

        /// 預期可以選擇的動作
        var resolutions: [LaunchResolution] {
            switch self {
            case .restorableOrders:
                [.restoreFromSharedStore, .moveSharedLedgerAside]

            case .incompleteOrders:
                [.moveSharedLedgerAside]

            case .retired, .retiredWithoutFile:
                [.startEmpty]
            }
        }
    }

    /// 說明會因為裝置上的資料而不同的確認視窗
    enum ConfirmationExample: CaseIterable, Sendable {

        /// 移開之後由使用者選擇怎麼開始
        case moveAsideThenChoose

        /// 移開之後匯入 SwiftData
        case moveAsideThenImport

        /// SwiftData 沒有訂單，移開之後是空白的帳本
        case moveAsideWithEmptyStore

        /// 裝置上沒有 SwiftData，移開之後是空白的帳本
        case moveAsideWithoutStore

        /// 不還原另一份資料，移開之後匯入沒有訂單的 SwiftData
        case declineRestoring

        /// 不還原另一份資料，裝置上也沒有 SwiftData
        case declineRestoringWithoutStore

        /// 讀得到共用資料庫的紀錄，由它決定使用哪一份資料
        case continueWithRecords

        /// 讀不到任何紀錄，會匯入可能不是最新的 SwiftData
        case continueWithLegacyData

        /// 讀不到任何紀錄，也沒有 SwiftData
        case continueWithoutLegacyData

        /// 寫不出備份，SwiftData 的內容還讀得到
        case recoverBeforeBackup

        /// SwiftData 的內容讀不出來
        case recoverUnreadableStore

        /// 使用者選擇的動作
        var resolution: LaunchResolution {
            switch self {
            case .moveAsideThenChoose, .moveAsideThenImport, .moveAsideWithEmptyStore,
                 .moveAsideWithoutStore, .declineRestoring, .declineRestoringWithoutStore:
                .moveSharedLedgerAside

            case .continueWithRecords, .continueWithLegacyData, .continueWithoutLegacyData:
                .continueWithLocalData

            case .recoverBeforeBackup, .recoverUnreadableStore:
                .recoverLegacyStore
            }
        }

        /// 畫面顯示的原因
        var reason: LaunchBlockReason {
            switch self {
            case .moveAsideThenChoose, .moveAsideThenImport, .moveAsideWithoutStore:
                .sharedUnavailable(.damaged)

            case .moveAsideWithEmptyStore:
                .openingInterrupted(canMoveAside: true)

            case .declineRestoring, .declineRestoringWithoutStore:
                .legacyStoreEmpty(canRestore: true)

            case .continueWithRecords:
                .stateFileUnreadable(canRebuildFromLedger: true)

            case .continueWithLegacyData, .continueWithoutLegacyData:
                .stateFileUnreadable(canRebuildFromLedger: false)

            case .recoverBeforeBackup:
                .switchAborted(.backupFailed)

            case .recoverUnreadableStore:
                .switchAborted(.legacyStoreUnavailable)
            }
        }

        /// SwiftData 的狀況
        var legacyStore: LegacyStoreSummary {
            switch self {
            case .moveAsideThenChoose:
                .retired(dataThrough: EpochMilliseconds(1_000), isStored: true)

            case .moveAsideThenImport, .continueWithRecords, .continueWithLegacyData,
                 .recoverUnreadableStore:
                .pending(orderCount: nil)

            case .recoverBeforeBackup:
                .pending(orderCount: 12)

            case .moveAsideWithEmptyStore, .declineRestoring:
                .pending(orderCount: 0)

            case .moveAsideWithoutStore, .declineRestoringWithoutStore,
                 .continueWithoutLegacyData:
                .missing
            }
        }

        /// 預期的說明
        var messageKey: String {
            switch self {
            case .moveAsideThenChoose:
                "launch.block.message.confirmMoveAsideThenChoose"

            case .moveAsideThenImport:
                "launch.block.message.confirmMoveAsideThenImport"

            case .moveAsideWithEmptyStore, .moveAsideWithoutStore, .declineRestoringWithoutStore:
                "launch.block.message.confirmMoveAsideThenEmpty"

            case .declineRestoring:
                "launch.block.message.confirmEmpty"

            case .continueWithRecords:
                "launch.block.message.confirmRecordedData"

            case .continueWithLegacyData:
                "launch.block.message.confirmLegacyData"

            case .continueWithoutLegacyData:
                "launch.block.message.confirmDeviceData"

            case .recoverBeforeBackup:
                "launch.block.message.confirmReplaceBeforeBackup"

            case .recoverUnreadableStore:
                "launch.block.message.confirmReplaceUnreadable"
            }
        }
    }
}
