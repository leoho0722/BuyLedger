//
//  PersistenceStatusKey.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Dependencies

/// 把 SwiftData 資料庫的開啟結果註冊進 TCA 依賴系統，讓 App 進入點之外的啟動設定也能讀取
enum PersistenceStatusKey: DependencyKey {

    /// 開啟結果由 App 進入點注入，沒有注入代表啟動順序有誤，直接中止
    static var liveValue: PersistenceContainer.Status {
        fatalError("The persistence status must be injected by AppLaunchConfigurator.")
    }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// SwiftData 資料庫開不開得起來
    var persistenceStatus: PersistenceContainer.Status {
        get { self[PersistenceStatusKey.self] }
        set { self[PersistenceStatusKey.self] = newValue }
    }
}
