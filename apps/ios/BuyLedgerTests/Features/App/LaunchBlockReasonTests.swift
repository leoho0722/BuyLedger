//
//  LaunchBlockReasonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LaunchBlockReason` 的單元測試，涵蓋每一種原因的說明、筆數標籤與可以選擇的動作
struct LaunchBlockReasonTests {

    // MARK: - Tests

    // spectra-scenario: primary-store-switch / A truncated database file
    /// 驗證每一種原因都補充需要的說明：檔案會保留、重試以外的處理方式，或沒有要補充
    ///
    /// - Parameter reason: 阻擋的原因
    @Test("每一種原因只補充需要的說明", arguments: LaunchBlockReason.testCases)
    func hint_每一種阻擋原因_只補充需要的說明(reason: LaunchBlockReason) {
        // Given
        let block = LaunchBlock(reason: reason, legacyStore: .pending(orderCount: 2))

        // When
        let hint = block.hint(locale: Locale(identifier: "zh_TW"), timeZone: .gmt)

        // Then
        #expect(hint?.key == expectedHintKey(for: reason))
    }

    /// 驗證每一種原因列出的動作；只有較新的版本能處理的原因沒有動作，其他都至少有一個
    ///
    /// - Parameter reason: 阻擋的原因
    @Test("每一種原因列出的動作", arguments: LaunchBlockReason.testCases)
    func resolutions_每一種阻擋原因_列出可以選擇的動作(reason: LaunchBlockReason) {
        // Given
        let expected = expectedResolutions(for: reason)

        // When
        let resolutions = reason.resolutions

        // Then
        #expect(resolutions == expected)
        #expect(resolutions.isEmpty == (reason == .newerState))
    }

    /// 驗證確定 SwiftData 是舊資料時才說成舊資料，等著匯入或分不出新舊時不說
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - titleKey: 預期的筆數標籤
    @Test(
        "確定較舊時才說成舊資料",
        arguments: [
            (.stateFileUnreadable(canRebuildFromLedger: false), "launch.block.label.deviceOrders"),
            (.stateFileUnwritable, "launch.block.label.deviceOrders"),
            (.insufficientSpace(requiredByteCount: 1_000), "launch.block.label.deviceOrders"),
            (.openingInterrupted(canMoveAside: true), "launch.block.label.deviceOrders"),
            (.legacyStoreEmpty(canRestore: true), "launch.block.label.currentOrders"),
            (.sharedUnavailable(.damaged), "launch.block.label.legacyOrders"),
        ] as [(LaunchBlockReason, String)]
    )
    func legacyOrdersTitle_各種原因_確定較舊時才說成舊資料(
        reason: LaunchBlockReason,
        titleKey: String
    ) {
        // When
        let title = reason.legacyOrdersTitle

        // Then
        #expect(title.key == titleKey)
    }

    // spectra-scenario: primary-store-switch / The shared database file is missing
    /// 驗證之後看不到現在資料的動作以警示樣式呈現，其他動作不用
    ///
    /// - Parameter resolution: 使用者可以選擇的動作
    @Test("之後看不到現在資料的動作以警示樣式呈現", arguments: LaunchResolution.allCases)
    func isDestructive_每一種動作_之後看不到現在的資料才警示(resolution: LaunchResolution) {
        // When
        let isDestructive = resolution.isDestructive

        // Then
        switch resolution {
        case .recoverLegacyStore, .moveSharedLedgerAside:
            #expect(isDestructive)

        case .retry, .continueWithLocalData, .restoreFromSharedLedger, .startEmpty,
             .importRetiredStore:
            #expect(!isDestructive)
        }
    }

    // spectra-scenario: primary-store-switch / The integrity check does not complete
    /// 驗證這次打不開和內容有問題分開說明，只有後者請使用者處理；兩種都能重試與移開
    ///
    /// - Parameters:
    ///   - cause: 不能使用的原因
    ///   - titleKey: 預期的標題
    ///   - messageKey: 預期的說明
    @Test(
        "打不開與內容有問題的標題和說明不同",
        arguments: [
            (.unreadable, "launch.block.label.ledgerNotOpened", "launch.block.message.sharedUnreadable"),
            (.damaged, "launch.block.label.ledgerNeedsAttention", "launch.block.message.sharedDamaged"),
        ] as [(SharedUnavailableCause, String, String)]
    )
    func sharedUnavailable_打不開或內容有問題_分開說明(
        cause: SharedUnavailableCause,
        titleKey: String,
        messageKey: String
    ) {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(cause)

        // When
        let message = reason.message(locale: Locale(identifier: "zh_TW"))

        // Then
        #expect(reason.title.key == titleKey)
        #expect(message.key == messageKey)
        #expect(reason.resolutions == [.retry, .moveSharedLedgerAside])
    }

    /// 驗證退役的紀錄寫不進去時的標題與說明，和狀態檔不能寫入時相同
    @Test("退役的紀錄寫不進去時說明狀態檔不能寫入")
    func retirementNotRecorded_寫不進去_說明狀態檔不能寫入() {
        // Given
        let blockReason = LaunchBlockReason.retirementNotRecorded

        // When
        let message = blockReason.message(locale: Locale(identifier: "zh_TW"))

        // Then
        #expect(blockReason.title.key == "common.general.label.unableOpenData")
        #expect(message.key == "launch.block.message.migrationStateFileUnavailable")
    }

    /// 驗證共用資料庫的筆數標籤和說明用同一個名稱：說明稱它為帳本時不說成另一份資料
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - titleKey: 預期的筆數標籤
    @Test(
        arguments: [
            (.sharedUnavailable(.damaged), "launch.block.label.ledgerOrders"),
            (.retirementNotRecorded, "launch.block.label.ledgerOrders"),
            (.moveAsideUnfinished, "launch.block.label.ledgerOrders"),
            (.openingInterrupted(canMoveAside: true), "launch.block.label.ledgerOrders"),
            (.stateFileUnreadable(canRebuildFromLedger: false), "launch.block.label.sharedOrders"),
            (.legacyStoreEmpty(canRestore: true), "launch.block.label.sharedOrders"),
        ] as [(LaunchBlockReason, String)]
    )
    func sharedOrdersTitle_各種原因_和說明用同一個名稱(
        reason: LaunchBlockReason,
        titleKey: String
    ) {
        // When
        let title = reason.sharedOrdersTitle

        // Then
        #expect(title.key == titleKey)
    }

    /// 驗證沒有切換的每一種原因各有自己的說明，筆數的標籤不說成舊資料
    ///
    /// - Parameter reason: 沒有切換的原因
    @Test("沒有切換的每一種原因各有說明", arguments: MigrationAttentionReason.allCases)
    func switchNotCompleted_每一種原因_各有自己的說明(reason: MigrationAttentionReason) {
        // Given
        let blockReason = LaunchBlockReason.switchNotCompleted(reason)

        // When
        let messageKey = blockReason.message(locale: Locale(identifier: "zh_TW")).key

        // Then
        #expect(messageKey == expectedMessageKey(for: reason))
        #expect(blockReason.title.key == "launch.block.label.migrationUnfinished")
        #expect(blockReason.legacyOrdersTitle.key == "launch.block.label.deviceOrders")
        #expect(blockReason.sharedOrdersTitle.key == "launch.block.label.migratedOrders")
        #expect(blockReason.attentionReason == reason)
    }
}

// MARK: - Private Method

private extension LaunchBlockReasonTests {

    /// 有還沒退役的 SwiftData 時的補充說明，新增原因時這裡也要補上
    ///
    /// - Parameter reason: 阻擋的原因
    /// - Returns: 補充說明的本地化 key，沒有要補充時為 `nil`
    func expectedHintKey(for reason: LaunchBlockReason) -> String? {
        switch reason {
        case .newerState, .sharedUnavailable(.notCreated), .sharedUnavailable(.damaged),
             .legacyStoreEmpty:
            nil

        case .stateFileUnreadable, .stateFileUnwritable, .insufficientSpace,
             .retirementNotRecorded, .moveAsideUnfinished:
            "launch.block.message.filesKept"

        case .sharedUnavailable(.newerSchema):
            "launch.block.message.newerSchemaHint"

        case .sharedUnavailable:
            "launch.block.message.moveAsideKeepsFiles"

        case .openingInterrupted(canMoveAside: true):
            "launch.block.message.openingInterruptedHint"

        case .openingInterrupted(canMoveAside: false), .switchNotCompleted:
            "launch.block.message.migrationDataKept"

        case .legacyStoreRetired:
            "launch.block.message.retiredDataMissing"
        }
    }

    /// 每一種原因可以選擇的動作，新增原因時這裡也要補上
    ///
    /// - Parameter reason: 阻擋的原因
    /// - Returns: 依顯示順序排列的動作
    func expectedResolutions(for reason: LaunchBlockReason) -> [LaunchResolution] {
        switch reason {
        case .newerState:
            []

        case .stateFileUnwritable, .insufficientSpace, .retirementNotRecorded,
             .moveAsideUnfinished, .sharedUnavailable(.notCreated),
             .openingInterrupted(canMoveAside: false):
            [.retry]

        case .stateFileUnreadable:
            [.retry, .continueWithLocalData]

        case .sharedUnavailable, .openingInterrupted(canMoveAside: true),
             .switchNotCompleted(.sharedLedgerIsPrimary),
             .switchNotCompleted(.sharedLedgerUnreadable):
            [.retry, .moveSharedLedgerAside]

        case .legacyStoreEmpty(canRestore: true):
            [.restoreFromSharedLedger, .moveSharedLedgerAside]

        case .legacyStoreEmpty(canRestore: false):
            [.moveSharedLedgerAside]

        case .legacyStoreRetired:
            [.startEmpty, .importRetiredStore]

        case .switchNotCompleted(.legacyStoreUnavailable), .switchNotCompleted(.backupFailed):
            [.retry, .recoverLegacyStore]

        case .switchNotCompleted:
            [.retry]
        }
    }

    /// 沒有切換時阻擋畫面的說明，新增原因時這裡也要補上
    ///
    /// - Parameter reason: 沒有切換的原因
    /// - Returns: 說明的本地化 key
    func expectedMessageKey(for reason: MigrationAttentionReason) -> String {
        switch reason {
        case .newerStateFile:
            "launch.block.message.migrationNewerStateFile"

        case .stateFileUnavailable:
            "launch.block.message.migrationStateFileUnavailable"

        case .sharedLedgerIsPrimary:
            "launch.block.message.migrationSharedStoreIsPrimary"

        case .moveAsideUnfinished:
            "launch.block.message.migrationMoveAsideUnfinished"

        case .sharedLedgerUnreadable:
            "launch.block.message.migrationSharedDatabaseUnreadable"

        case .tooManyMovedAsideCopies:
            "launch.block.message.migrationTooManyMovedAsideCopies"

        case .legacyStoreUnavailable:
            "launch.block.message.migrationLegacyStoreUnavailable"

        case .legacyStoreEmpty:
            "launch.block.message.migrationLegacyStoreEmpty"

        case .insufficientSpace:
            "launch.block.message.migrationInsufficientSpace"

        case .backupFailed:
            "launch.block.message.migrationBackupFailed"

        case .repeatedFailures:
            "launch.block.message.migrationRepeatedFailures"

        case .repeatedInterruptions:
            "launch.block.message.migrationRepeatedInterruptions"

        case .switchAborted:
            "launch.block.message.migrationSwitchAborted"
        }
    }
}
