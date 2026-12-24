//
//  MigrationBackupPurpose.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 原始備份以外的冷備份是為了什麼而寫，原始值是備份目錄名的開頭
enum MigrationBackupPurpose: String, CaseIterable, Sendable {

    /// 改回以 SwiftData 為主之前
    case landing

    /// 以共用資料庫為主時，把 SwiftData 對齊之前
    case alignment
}
