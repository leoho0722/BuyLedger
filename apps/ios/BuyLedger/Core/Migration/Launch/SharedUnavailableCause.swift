//
//  SharedUnavailableCause.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 要使用共用資料庫，這個版本卻不能使用它的原因
enum SharedUnavailableCause: CaseIterable, Codable, Hashable, Sendable {

    /// 找不到檔案
    case fileMissing

    /// 由較新版本的 App 寫入
    case newerSchema

    /// 檔案打不開、讀不出遷移狀態，或這次沒有檢查完
    case unreadable

    /// 檔案的內容毀損
    case damaged

    /// 三種完成標記都沒有，不是完整的帳本
    case importNotCompleted

    /// 連續幾次開啟或移開時 App 都被終止，這次沒有開啟
    case repeatedInterruptions

    /// 還沒有共用資料庫，也建立不起來
    case notCreated
}
