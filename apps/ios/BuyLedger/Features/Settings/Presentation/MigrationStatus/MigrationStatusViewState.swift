//
//  MigrationStatusViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 資料遷移狀態頁顯示的值
struct MigrationStatusViewState: Equatable, Sendable {

    // MARK: - Properties

    /// 遷移目前的模式，還沒收到時為 `nil`
    var mode: MigrationMode?

    /// 兩個資料庫的筆數與遷移紀錄，還沒讀出時為 `nil`
    var report: MigrationReport?

    /// 從阻擋畫面打開時的阻擋原因，主內容裡打開時為 `nil`
    var blockReason: LaunchBlockReason?
}

// MARK: - Init

extension MigrationStatusViewState {

    /// 建立還沒收到引擎狀態時的內容
    ///
    /// - Parameter blockReason: 從阻擋畫面打開時的阻擋原因，先由它顯示需要處理；由設定頁打開時為 `nil`
    init(openedFrom blockReason: LaunchBlockReason?) {
        self.init(
            mode: (blockReason?.attentionReason).map { .needsAttention($0) },
            blockReason: blockReason
        )
    }
}

// MARK: - Nested Types

extension MigrationStatusViewState {

    /// 狀態頁一個區段的內容
    enum SectionContent<Item: Equatable & Sendable>: Equatable, Sendable {

        /// 還沒讀出或讀不到
        case unavailable

        /// 讀得到，但沒有可以列出的項目
        case empty

        /// 有可以列出的項目
        ///
        /// - Parameter items: 要列出的項目
        case items([Item])
    }

    /// 一種紀錄在兩個資料庫的筆數；匯入完成之後是匯入當時的筆數，完成之前只有 SwiftData 目前的筆數
    struct RecordCount: Equatable, Sendable {

        /// 紀錄的種類
        let entity: DatasetEntity

        /// SwiftData 的筆數，讀不出來時為 `nil`
        let legacyCount: Int?

        /// 共用資料庫的筆數，讀不出來或匯入沒有完成時為 `nil`
        let sharedCount: Int?
    }
}

// MARK: - Computed Properties

extension MigrationStatusViewState {

    /// 筆數區段的內容；匯入沒有完成時共用資料庫的筆數不是結果，不列出來
    var countsContent: SectionContent<RecordCount> {
        guard let report else {
            return .unavailable
        }

        switch report.ledger {
        case .missing:
            // 阻擋時要列出和阻擋畫面一樣讀得到的筆數
            guard blockReason != nil else {
                return .empty
            }

        case .readable(let status) where status.importCompletedAt != nil:
            // 兩邊相同才算匯入完成，所以是同一份筆數；切換之後不再開啟 SwiftData，算不出它目前的筆數
            return .items(
                makeRecordCounts(
                    legacy: status.importedRecordCounts,
                    shared: status.importedRecordCounts
                )
            )

        case .readable:
            guard mode?.attentionReason != nil else {
                return .empty
            }

        case .notOpened, .newerSchema, .unopenable, .unreadable:
            break
        }

        return .items(makeRecordCounts(legacy: report.legacyRecordCounts, shared: nil))
    }

    /// 列出的是匯入當時的筆數，要說明不包含之後的變更
    var showsImportedCounts: Bool {
        guard let status = report?.ledger.status else {
            return false
        }
        return status.importCompletedAt != nil && status.importedRecordCounts != nil
    }

    /// 帳本從空白開始，沒有匯入過舊資料；還沒讀出時不算
    var isStartedEmpty: Bool {
        guard mode == .sharedPrimary, let status = report?.ledger.status else {
            return false
        }
        return status.importCompletedAt == nil
    }

    /// 要不要顯示移開保留的共用資料庫：有移開過，或讀不到有沒有
    var showsMovedAsideLedgers: Bool {
        guard let report else {
            return false
        }
        return report.movedAsideLedgers?.isEmpty != true
    }

    /// 問題區段的內容；讀不到共用資料庫時，不能說成沒有問題
    var issuesContent: SectionContent<MigrationIssue> {
        switch report?.ledger {
        case .missing:
            .empty

        case .readable(let status):
            status.issues.isEmpty ? .empty : .items(status.issues)

        case .notOpened, .newerSchema, .unopenable, .unreadable, nil:
            .unavailable
        }
    }

    /// 能不能要求重新檢查，遷移停下來需要處理時才有作用
    var isRecheckAvailable: Bool {
        mode?.attentionReason != nil
    }
}

// MARK: - Internal Method

extension MigrationStatusViewState {

    /// 換成引擎回報的狀態
    ///
    /// - Parameter status: 目前的狀態
    mutating func receive(_ status: MigrationStatus) {
        mode = status.mode
        report = status.report
        if case .blocked(let block) = status.gate {
            blockReason = block.reason
        } else {
            blockReason = nil
        }
    }

    /// 說明資料能不能正常使用；需要處理時是原因，和阻擋畫面的說明相同
    ///
    /// - Parameter locale: App 語言的 `locale`
    /// - Returns: 說明文字；還沒收到狀態，或讀不出共用資料庫而不能說正常時為 `nil`
    func statusMessage(locale: Locale) -> LocalizedStringResource? {
        switch mode {
        case .needsAttention(let reason):
            (blockReason ?? .switchNotCompleted(reason)).message(locale: locale)

        case .notImported, .importing:
            "settings.migration.message.purpose"

        case .sharedPrimary:
            sharedPrimaryMessage

        case nil:
            nil
        }
    }
}

// MARK: - Private Method

private extension MigrationStatusViewState {

    /// 以共用資料庫為主時的說明，讀不出它的內容時為 `nil`
    var sharedPrimaryMessage: LocalizedStringResource? {
        guard report?.ledger.status != nil else {
            return nil
        }
        return isStartedEmpty
            ? "settings.migration.message.startedEmpty"
            : "settings.migration.message.migrated"
    }

    /// 依固定的順序列出每一種紀錄的筆數
    ///
    /// - Parameters:
    ///   - legacyCounts: SwiftData 的筆數，讀不出來時為 `nil`
    ///   - sharedCounts: 共用資料庫的筆數，讀不出來或匯入沒有完成時為 `nil`
    /// - Returns: 每一種紀錄各一項
    func makeRecordCounts(
        legacy legacyCounts: [DatasetEntity: Int]?,
        shared sharedCounts: [DatasetEntity: Int]?
    ) -> [RecordCount] {
        DatasetEntity.allCases.map { entity in
            RecordCount(
                entity: entity,
                legacyCount: legacyCounts?[entity],
                sharedCount: sharedCounts?[entity]
            )
        }
    }
}
