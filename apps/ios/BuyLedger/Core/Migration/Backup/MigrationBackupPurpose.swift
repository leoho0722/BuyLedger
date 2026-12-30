//
//  MigrationBackupPurpose.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 原始備份以外的冷備份是為了什麼而寫，原始值是備份目錄名的開頭
enum MigrationBackupPurpose: String, CaseIterable, Sendable {

    /// 再匯入已經退役的 SwiftData 之前；之前的版本在改回以 SwiftData 為主之前也寫這一種
    case retiredStoreImport = "landing"

    /// 之前的版本更新 SwiftData 之前；現在不再寫，只用來辨認留下的備份
    case alignment
}
