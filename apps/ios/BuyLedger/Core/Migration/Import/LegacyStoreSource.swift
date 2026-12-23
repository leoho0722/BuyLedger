//
//  LegacyStoreSource.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 匯入時讀取的 SwiftData 資料庫放在哪裡
enum LegacyStoreSource: Equatable, Sendable {

    /// 資料存在檔案，匯入前檢查剩餘空間並寫冷備份
    ///
    /// - Parameter url: 資料庫檔案的位置
    case file(URL)

#if DEBUG
    /// 資料只在記憶體，沒有檔案可以備份；只給測試使用，正式版沒有這個選項，才不會漏掉冷備份
    case inMemory
#endif
}
