//
//  MigrationMode.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 遷移目前所處的階段
enum MigrationMode: Equatable, Sendable {

    /// 還沒匯入
    case notImported

    /// 正在匯入
    case importing

    /// 匯入完成
    case imported

    /// 正在比對兩個資料庫
    case comparing

    /// 已經以共用資料庫為主
    case sharedPrimary

    /// 無法繼續，需要處理
    ///
    /// - Parameter reason: 無法繼續的原因
    case needsAttention(MigrationAttentionReason)

    // MARK: - Properties

    /// 匯入連續失敗達到這個次數後不再自動嘗試
    static let maximumConsecutiveFailures = 3

    /// 匯入與比對連續這麼多次沒有結束後不再自動執行；使用者自己關閉 App 也會算一次，因此比連續失敗寬鬆
    static let maximumUnfinishedImports = 5

    /// 移開保留的共用資料庫達到這個數量後不再自動移開
    static let maximumMovedAsideCopies = 3

    // MARK: - Init

    /// 依兩個資料庫的紀錄決定模式
    ///
    /// - Parameters:
    ///   - stateAccess: 狀態檔的讀取結果
    ///   - ledgerAccess: 共用資料庫的開啟與讀取結果
    ///   - movedAsideCopyCount: 移開保留的共用資料庫有幾份
    ///   - buildPrimaryStore: 這個版本要以哪一個資料庫為主
    init(
        stateAccess: MigrationStateStore.Access,
        ledgerAccess: SharedLedgerAccess,
        movedAsideCopyCount: Int,
        buildPrimaryStore: MigrationPrimaryStore
    ) {
        switch stateAccess {
        case .newerSchema:
            self = .needsAttention(.newerStateFile)

        case .notEstablished, .unreadable:
            self = .needsAttention(.stateFileUnavailable)

        case .established(let state) where state.primaryStore == .shared:
            guard buildPrimaryStore == .shared else {
                self = .needsAttention(.sharedStoreIsPrimary)
                return
            }
            if state.unfinishedImportCount >= Self.maximumUnfinishedImports {
                self = .needsAttention(.repeatedInterruptions)
            } else if ledgerAccess.status?.orderIDsMissingPhotos.isEmpty == false {
                self = .needsAttention(.photosMissing)
            } else {
                self = .sharedPrimary
            }

        case .established(let state) where state.pendingMoveAsideDirectoryName != nil:
            self = .needsAttention(.moveAsideUnfinished)

        case .established(let state):
            self.init(ledgerAccess: ledgerAccess, movedAsideCopyCount: movedAsideCopyCount)
            guard [.notImported, .imported].contains(self) else {
                return
            }
            if state.unfinishedImportCount >= Self.maximumUnfinishedImports {
                self = .needsAttention(.repeatedInterruptions)
            } else if buildPrimaryStore == .shared {
                // 啟動時應該已經切換，仍以 SwiftData 為主代表切換中止
                self = .needsAttention(.switchAborted)
            }
        }
    }

    /// 以 SwiftData 為主時，依共用資料庫的狀況決定模式
    ///
    /// - Parameters:
    ///   - ledgerAccess: 共用資料庫的開啟與讀取結果
    ///   - movedAsideCopyCount: 移開保留的共用資料庫有幾份
    private init(ledgerAccess: SharedLedgerAccess, movedAsideCopyCount: Int) {
        switch ledgerAccess {
        case .missing:
            self = .notImported

        case .readable(let status) where status.isImported:
            self = .imported

        case .readable(let status)
                where status.consecutiveImportFailures >= Self.maximumConsecutiveFailures:
            self = .needsAttention(.repeatedFailures)

        case .readable:
            self = .notImported

        case .notOpened:
            // 狀態檔允許卻沒有開啟，是因為之前一直在開啟時終止
            self = .needsAttention(.repeatedInterruptions)

        case .newerSchema, .unopenable, .unreadable:
            self = .needsAttention(
                movedAsideCopyCount >= Self.maximumMovedAsideCopies
                    ? .tooManyMovedAsideCopies
                    : .sharedDatabaseUnreadable
            )
        }
    }
}

// MARK: - Computed Properties

extension MigrationMode {

    /// 狀態頁顯示的模式名稱
    var title: LocalizedStringResource {
        switch self {
        case .notImported:
            "settings.migration.label.notStarted"

        case .importing:
            "settings.migration.label.inProgress"

        case .imported:
            "settings.migration.label.completed"

        case .comparing:
            "settings.migration.label.comparing"

        case .sharedPrimary:
            "settings.migration.label.sharedPrimary"

        case .needsAttention:
            "settings.migration.label.needsAttention"
        }
    }

    /// 無法繼續的原因，其他模式為 `nil`
    var attentionReason: MigrationAttentionReason? {
        guard case .needsAttention(let reason) = self else {
            return nil
        }
        return reason
    }
}
