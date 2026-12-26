//
//  MigrationAttentionReason.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 遷移無法繼續的原因
enum MigrationAttentionReason: CaseIterable, Sendable {

    /// 狀態檔由較新版本的 App 寫入
    case newerStateFile

    /// 狀態檔讀不到或寫不進去
    case stateFileUnavailable

    /// 主要來源已經是共用資料庫
    case sharedStoreIsPrimary

    /// 移開共用資料庫的動作沒有做完
    case moveAsideUnfinished

    /// 共用資料庫打不開、建立不起來或讀不出內容
    case sharedDatabaseUnreadable

    /// 移開保留的共用資料庫太多
    case tooManyMovedAsideCopies

    /// SwiftData 的資料庫無法使用
    case legacyStoreUnavailable

    /// SwiftData 沒有訂單，共用資料庫卻有；清空後就找不回來，所以不重新匯入
    case legacyStoreEmpty

    /// 儲存空間不足
    case insufficientSpace

    /// 冷備份失敗
    case backupFailed

    /// 匯入連續失敗太多次
    case repeatedFailures

    /// 匯入或比對連續太多次沒有結束就中斷
    case repeatedInterruptions

    /// 沒有改以共用資料庫為主，下次啟動會再試一次
    case switchAborted

    /// 以共用資料庫為主時，SwiftData 沒有對齊成相同，已經停止寫回；下次啟動會再試一次
    case alignmentFailed

    /// 以共用資料庫為主時，SwiftData 打不開或讀不出來，沒有寫回；下次啟動會再試一次
    case writeBackUnavailable

    /// 有訂單的照片在兩個資料庫都找不到，其他資料都相同
    case photosMissing
}

// MARK: - Computed Properties

extension MigrationAttentionReason {

    /// 狀態頁顯示的原因與處理方式
    var message: LocalizedStringResource {
        switch self {
        case .newerStateFile:
            "settings.migration.message.newerStateFile"

        case .stateFileUnavailable:
            "settings.migration.message.stateFileUnavailable"

        case .sharedStoreIsPrimary:
            "settings.migration.message.sharedStoreIsPrimary"

        case .moveAsideUnfinished:
            "settings.migration.message.moveAsideUnfinished"

        case .sharedDatabaseUnreadable:
            "settings.migration.message.sharedDatabaseUnreadable"

        case .tooManyMovedAsideCopies:
            "settings.migration.message.tooManyMovedAsideCopies"

        case .legacyStoreUnavailable:
            "settings.migration.message.legacyStoreUnavailable"

        case .legacyStoreEmpty:
            "settings.migration.message.legacyStoreEmpty"

        case .insufficientSpace:
            "settings.migration.message.insufficientSpace"

        case .backupFailed:
            "settings.migration.message.backupFailed"

        case .repeatedFailures:
            "settings.migration.message.repeatedFailures"

        case .repeatedInterruptions:
            "settings.migration.message.repeatedInterruptions"

        case .switchAborted:
            "settings.migration.message.switchAborted"

        case .alignmentFailed:
            "settings.migration.message.alignmentFailed"

        case .writeBackUnavailable:
            "settings.migration.message.writeBackUnavailable"

        case .photosMissing:
            "settings.migration.message.photosMissing"
        }
    }
}
