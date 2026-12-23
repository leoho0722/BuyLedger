//
//  RepositoryScenarioOutcome.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 對照檔內一個讀寫情境的結果
struct RepositoryScenarioOutcome: Codable, Sendable {

    // MARK: - Properties

    /// 每個操作的回傳內容，順序和操作相同
    var results: [RepositoryResult]

    /// 全部操作完成後的帳本，每一筆紀錄一行
    var snapshot: [String]
}
