//
//  SharedUnavailableCause.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 共用資料庫是主要來源，這個版本卻不能使用它的原因
enum SharedUnavailableCause: CaseIterable, Codable, Hashable, Sendable {

    /// 找不到檔案
    case fileMissing

    /// 由較新版本的 App 寫入
    case newerSchema

    /// 檔案打不開，或讀不出遷移狀態
    case unreadable

    /// 檔案的內容毀損
    case damaged

    /// 沒有匯入完成的標記，還沒填入完整的資料
    case importNotCompleted

    /// 沒有訂單，SwiftData 卻有
    case ordersMissing

    /// 連續幾次開啟或移開時 App 都被終止，這次沒有開啟
    case repeatedInterruptions
}
