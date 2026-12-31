//
//  MigrationStateStoreTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// `MigrationStateStore` 測試共用的固定內容與模擬的錯誤
enum MigrationStateStoreTestSupport {

    // MARK: - Properties

    /// 由版號 100 寫入、以 SwiftData 為主的狀態檔
    static let swiftDataStateJSON = """
        {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
        "everSharedPrimary": false}
        """

    /// 由版號 100 寫入、在 1000 切換到共用資料庫的狀態檔
    static let sharedStateJSON = """
        {"schemaVersion": 1, "primaryStore": "shared", "writerBuild": "100",
        "everSharedPrimary": true, "switchedAt": 1000}
        """
}

// MARK: - Nested Types

extension MigrationStateStoreTestSupport {

    /// 模擬的寫檔錯誤
    enum WriteError: Error {

        /// 檔案沒有寫入
        case notWritten
    }
}
