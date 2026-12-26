//
//  LaunchBlockReasonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LaunchBlockReason` 顯示文字的單元測試：什麼時候提示安裝較新的版本，以及什麼時候說成舊資料
struct LaunchBlockReasonTests {

    // MARK: - Tests

    // spectra-scenario: shadow-dual-write / The landing cannot be verified
    // spectra-scenario: primary-store-switch / A truncated database file
    /// 驗證寫不回去時提示可以安裝回較新的版本，共用資料庫不能使用時說明檔案都會保留，其他原因沒有補充
    ///
    /// - Parameter reason: 阻擋的原因
    @Test(arguments: LaunchBlockReason.testCases)
    func hint_每一種阻擋原因_只補充需要的說明(reason: LaunchBlockReason) {
        // Given
        let expectedKey: String? = switch reason {
        case .landingFailed:
            "launch.block.message.newerVersionHint"

        case .sharedUnavailable:
            "launch.block.message.filesKept"

        case .switchAborted:
            "launch.block.message.migrationDataKept"

        case .newerState, .stateFileUnavailable, .insufficientSpace, .legacyStoreEmpty:
            nil
        }

        // When
        let hintKey = reason.hint?.key

        // Then
        #expect(hintKey == expectedKey)
    }

    /// 驗證分不出新舊或已經更新過時，筆數的標籤與動作名稱都不說成舊資料
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - titleKey: 預期的筆數標籤
    ///   - actionKey: 預期的動作名稱
    @Test(
        arguments: [
            (
                .stateFileUnavailable,
                "launch.block.label.deviceOrders",
                "launch.block.button.continueWithDeviceData"
            ),
            (
                .landingFailed(.photosMissing(orderIDs: ["A0005"]), attemptCount: 1),
                "launch.block.label.deviceOrders",
                "launch.block.button.continueWithoutPhotos"
            ),
            (
                .landingFailed(.notEqual, attemptCount: 2),
                "launch.block.label.legacyOrders",
                "launch.block.button.continueWithLegacyData"
            ),
            (
                .sharedUnavailable(.damaged),
                "launch.block.label.legacyOrders",
                "launch.block.button.continueWithLegacyData"
            ),
        ] as [(LaunchBlockReason, String, String)]
    )
    func title_以這台裝置上的資料繼續_只在確定較舊時說成舊資料(
        reason: LaunchBlockReason,
        titleKey: String,
        actionKey: String
    ) {
        // When
        let ordersTitle = reason.legacyOrdersTitle
        let actionTitle = reason.title(of: .continueWithLegacyStore)

        // Then
        #expect(ordersTitle.key == titleKey)
        #expect(actionTitle.key == actionKey)
    }

    /// 驗證空間不足時不說成舊資料：選擇維持沒有訂單時，SwiftData 是主要來源
    @Test
    func legacyOrdersTitle_空間不足_不說成舊資料() {
        // Given
        let reason = LaunchBlockReason.insufficientSpace(requiredByteCount: 1_000)

        // When
        let title = reason.legacyOrdersTitle

        // Then
        #expect(title.key == "launch.block.label.deviceOrders")
    }

    /// 驗證沒有切換的每一種原因都只能重試，各有自己的說明，筆數的標籤不說成舊資料
    ///
    /// - Parameter reason: 沒有切換的原因
    @Test("沒有切換的每一種原因都只能重試", arguments: MigrationAttentionReason.allCases)
    func switchAborted_每一種原因_只能重試(reason: MigrationAttentionReason) {
        // Given
        let blockReason = LaunchBlockReason.switchAborted(reason)
        let locale = Locale(identifier: "zh_TW")

        // When
        let resolutions = LaunchBlock(reason: blockReason).resolutions
        let resolutionsWithoutLegacyStore = LaunchBlock(
            reason: blockReason,
            isLegacyStoreAvailable: false
        ).resolutions
        let messageKey = blockReason.message(locale: locale).key

        // Then
        #expect(resolutions == [.retry])
        #expect(resolutionsWithoutLegacyStore == [.retry])
        #expect(messageKey == expectedMessageKey(for: reason))
        #expect(blockReason.title.key == "launch.block.label.migrationUnfinished")
        #expect(blockReason.legacyOrdersTitle.key == "launch.block.label.deviceOrders")
        #expect(blockReason.sharedOrdersTitle.key == "launch.block.label.migratedOrders")
    }
}

// MARK: - Private Methods

private extension LaunchBlockReasonTests {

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

        case .sharedStoreIsPrimary:
            "launch.block.message.migrationSharedStoreIsPrimary"

        case .moveAsideUnfinished:
            "launch.block.message.migrationMoveAsideUnfinished"

        case .sharedDatabaseUnreadable:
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

        case .alignmentFailed:
            "launch.block.message.migrationAlignmentFailed"

        case .writeBackUnavailable:
            "launch.block.message.migrationWriteBackUnavailable"

        case .photosMissing:
            "launch.block.message.migrationPhotosMissing"
        }
    }
}
