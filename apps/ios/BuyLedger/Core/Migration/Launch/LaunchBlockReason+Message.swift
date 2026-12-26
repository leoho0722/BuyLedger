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

        case .stateFileUnavailable:
            "launch.block.message.stateFileUnavailable"

        case .insufficientSpace(let byteCount):
            LocalizedStringResource(
                "launch.block.message.insufficientSpace",
                defaultValue: "\(byteCount.formatted(.byteCount(style: .file).locale(locale)))"
            )

        case .sharedUnavailable(let cause):
            cause.message

        case .landingFailed(let failure, _):
            failure.message

        case .legacyStoreEmpty(let canRestore):
            canRestore
                ? "launch.block.message.emptyWithRestorableOrders"
                : "launch.block.message.emptyWithIncompleteOrders"

        case .switchAborted(let reason):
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

        case .ordersMissing:
            "launch.block.message.sharedOrdersMissing"

        case .repeatedInterruptions:
            "launch.block.message.sharedRepeatedInterruptions"
        }
    }
}

private extension MigrationAttentionReason {

    /// 阻擋畫面的說明；狀態頁的說明以 App 仍能使用為前提，不能用在這裡
    var blockMessage: LocalizedStringResource {
        switch self {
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

private extension LandingFailure {

    /// 資料沒有更新完成的說明
    var message: LocalizedStringResource {
        switch self {
        case .interrupted:
            "launch.block.message.updateInterrupted"

        case .notEqual:
            "launch.block.message.updateNotEqual"

        case .photosMissing:
            "launch.block.message.photosMissing"

        case .failed:
            "launch.block.message.updateFailed"
        }
    }
}
