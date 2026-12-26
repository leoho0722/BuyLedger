//
//  MigrationFindingCode.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 匯入前的掃描以外，由 App 記錄的問題代碼；代碼保存在共用資料庫，不可以改名
enum MigrationFindingCode: String, CaseIterable, Sendable {

    /// 狀態檔不見了，由共用資料庫的紀錄重建
    case migrationStateMissing

    /// 同一次寫入在兩個資料庫的結果不同
    case shadowResultMismatch

    /// 不知道共用資料庫有沒有寫入
    case shadowResultUnknown

    /// 比對時兩個資料庫的紀錄不同
    case shadowRecordMismatch

    /// 每一筆紀錄都相同，但依幣別的金額合計不同
    case shadowTotalMismatch

    /// 資料相同，但同一次讀取的結果不同
    case shadowReadMismatch

    /// 比對時讀不出共用資料庫；共用模組在匯入後讀不回來時也用這個代碼
    case checksumUnavailable

    /// SwiftData 沒有訂單，共用資料庫卻有
    case legacyStoreEmpty

    /// 對齊時從 SwiftData 刪除了共用資料庫沒有的紀錄
    case alignmentRemoved

    /// 從 SwiftData 補回了共用資料庫遺失或毀損的照片檔
    case photoFileRestored

    /// 兩個資料庫都沒有這張照片
    case photoFileMissing

    /// App 與共用模組的公式結果不同
    case formulaMismatch

    /// 沒有改以共用資料庫為主
    case primarySwitchAborted
}
