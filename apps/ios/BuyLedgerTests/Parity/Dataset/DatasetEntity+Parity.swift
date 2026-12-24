//
//  DatasetEntity+Parity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

// MARK: - Codable

/// 對照檔以原始字串讀寫紀錄種類
extension DatasetEntity: @retroactive Codable {}
