//
//  LegacyStoreAccess.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// SwiftData 資料庫在這次啟動的狀況
enum LegacyStoreAccess: Equatable, Sendable {

    /// 裝置上沒有資料庫檔案
    case missing

    /// 檔案存在，這次啟動還沒有開啟
    case notOpened

    /// 已經正常開啟
    case opened

    /// 檔案存在但打不開；這時讀到的是空的替代資料庫，不可以計算筆數
    case unopenable
}
