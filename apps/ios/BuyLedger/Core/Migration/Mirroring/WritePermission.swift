//
//  WritePermission.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 帳本的寫入要不要在第二個資料庫重做
enum WritePermission: Sendable {

    /// 只寫主要來源
    case primaryOnly

    /// 要重做，但先留在佇列；已經取得快照，還沒匯入或比對完
    case holding

    /// 要重做，主要來源寫完就執行
    case shadow
}
