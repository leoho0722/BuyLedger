//
//  MigrationIssue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 共用資料庫記錄的一個遷移問題，不含姓名、備註、金額與名稱
struct MigrationIssue: Equatable, Sendable {

    /// 問題的種類；較新版本的 App 可能寫入這個版本不認得的代碼
    let code: String

    /// 有問題的紀錄種類，和特定種類無關時是空字串
    let entity: String

    /// 有問題的紀錄的編號或位置
    let reference: String

    /// 有問題的欄位，或其他不含個人內容的說明
    let detail: String
}

// MARK: - Init

extension MigrationIssue {

    /// 建立一個由 App 記錄的問題；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - code: 問題的代碼
    ///   - entity: 有問題的紀錄種類，和特定種類無關時為 `nil`
    ///   - reference: 有問題的紀錄的編號或位置
    ///   - detail: 不含個人內容的說明
    init(
        _ code: MigrationFindingCode,
        entity: DatasetEntity? = nil,
        reference: String = "",
        detail: String = ""
    ) {
        self.init(
            code: code.rawValue,
            entity: entity?.rawValue ?? "",
            reference: reference,
            detail: detail
        )
    }
}

// MARK: - Computed Properties

extension MigrationIssue {

    /// 交給共用模組記錄的問題
    var finding: SharedMigration.MigrationFinding {
        SharedMigration.MigrationFinding(
            code: code,
            entity: entity,
            reference: reference,
            detail: detail
        )
    }
}
