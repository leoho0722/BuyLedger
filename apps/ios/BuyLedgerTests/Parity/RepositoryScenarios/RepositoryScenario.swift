//
//  RepositoryScenario.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 對照檔內的一個讀寫情境
struct RepositoryScenario: Codable, Sendable {

    // MARK: - Properties

    /// 執行操作前的帳本
    var dataset = ParityDataset()

    /// 依序執行的操作
    var operations: [RepositoryOperation]
}
