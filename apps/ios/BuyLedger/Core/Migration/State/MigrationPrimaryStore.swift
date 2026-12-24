//
//  MigrationPrimaryStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 目前以哪一個資料庫為主
enum MigrationPrimaryStore: String, Decodable, Sendable {

    /// 以 SwiftData 的資料庫為主
    case swiftData

    /// 以共用資料庫為主
    case shared
}
