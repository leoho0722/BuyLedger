//
//  LaunchBlockReason+Message.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

// MARK: - Internal Method

/// 阻擋畫面與資料遷移狀態頁共用的說明
extension LaunchBlockReason {

    /// 說明發生了什麼事
    ///
    /// - Parameter locale: App 語言的 `locale`，用來格式化容量
    /// - Returns: 阻擋畫面的說明
    func message(locale: Locale) -> LocalizedStringResource {
        switch self {
        case .newerState:
            "launch.block.message.newerState"

        case .stateFileUnreadable:
            "launch.block.message.stateFileUnreadable"

        case .insufficientSpace(let byteCount):
            LocalizedStringResource(
                "launch.block.message.insufficientSpace",
                defaultValue: "\(byteCount.formatted(.byteCount(style: .file).locale(locale)))"
            )

        case .sharedUnavailable(let cause):
            cause.message

        case .stateFileUnwritable, .retirementNotRecorded:
            "launch.block.message.migrationStateFileUnavailable"

        case .moveAsideUnfinished:
            "launch.block.message.migrationMoveAsideUnfinished"

        case .openingInterrupted:
            "launch.block.message.openingInterrupted"

        case .legacyStoreEmpty(let canRestore):
            canRestore
                ? "launch.block.message.emptyWithRestorableOrders"
                : "launch.block.message.emptyWithIncompleteOrders"

        case .legacyStoreRetired:
            "launch.block.message.legacyStoreRetired"

        case .switchNotCompleted(let reason):
            reason.blockMessage
        }
    }
}

// MARK: - Private Properties

private extension SharedUnavailableCause {

    /// 不能使用共用資料庫的說明
    var message: LocalizedStringResource {
        switch self {
        case .fileMissing:
            "launch.block.message.sharedFileMissing"

        case .newerSchema:
            "launch.block.message.sharedNewerSchema"

        case .unreadable:
            "launch.block.message.sharedUnreadable"

        case .damaged:
            "launch.block.message.sharedDamaged"

        case .importNotCompleted:
            "launch.block.message.sharedImportNotCompleted"

        case .repeatedInterruptions:
            "launch.block.message.sharedRepeatedInterruptions"

        case .notCreated:
            "launch.block.message.sharedNotCreated"
        }
    }
}

private extension MigrationAttentionReason {

    /// 還沒改以共用資料庫為主的說明
    var blockMessage: LocalizedStringResource {
        switch self {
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
