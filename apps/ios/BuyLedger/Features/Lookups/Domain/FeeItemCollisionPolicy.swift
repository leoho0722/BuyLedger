//
//  FeeItemCollisionPolicy.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 編輯費用項目時，新名稱與另一個費用項目撞名的處理方式
enum FeeItemCollisionPolicy: CaseIterable, Sendable {

    /// 拒絕寫入
    case refuse

    /// 合併進既有項目，保留既有項目的設定
    case mergeKeepingExisting

    /// 合併進既有項目，改用編輯後的設定
    case mergeUsingEdited
}
