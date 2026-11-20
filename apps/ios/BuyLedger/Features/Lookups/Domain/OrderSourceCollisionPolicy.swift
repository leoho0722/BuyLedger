//
//  OrderSourceCollisionPolicy.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 編輯訂單來源時，新名稱與另一個訂單來源撞名的處理方式
enum OrderSourceCollisionPolicy: CaseIterable, Sendable {

    /// 拒絕寫入
    case refuse

    /// 合併進既有訂單來源
    case merge
}
