//
//  BLUITestPersistenceMode.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

#if DEBUG

/// UI 測試資料庫的儲存方式
enum BLUITestPersistenceMode: String, CaseIterable, Sendable {

    /// 每次啟動都在清空的暫存目錄建立新的資料庫
    case inMemory

    /// 使用可跨 App 重啟讀取的本機資料庫
    case persistent
}

#endif
