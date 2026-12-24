//
//  SharedStoreDamage.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 共用資料庫是主要來源時，讓它不能使用的各種方式
enum SharedStoreDamage: CaseIterable, Sendable {

    /// 刪掉整個目錄
    case directoryRemoved

    /// 把檔案內容換成不是資料庫的內容
    case contentReplaced

    /// 遷移狀態的內容讀不懂
    case statusUnreadable

    /// 檔案開頭記錄的空閒頁數和實際不同，讀寫正常但檢查不會通過
    case freePageCountChanged

    /// 結構版本比這個版本認得的新
    case schemaVersionRaised

    /// 匯入完成的標記不見
    case completionMarkerRemoved

    /// 訂單全部不見
    case ordersRemoved
}

// MARK: - Computed Properties

extension SharedStoreDamage {

    /// 阻擋畫面要顯示的原因
    var cause: SharedUnavailableCause {
        switch self {
        case .directoryRemoved:
            .fileMissing

        case .contentReplaced, .statusUnreadable:
            .unreadable

        case .freePageCountChanged:
            .damaged

        case .schemaVersionRaised:
            .newerSchema

        case .completionMarkerRemoved:
            .importNotCompleted

        case .ordersRemoved:
            .ordersMissing
        }
    }
}

// MARK: - Internal Method

extension SharedStoreDamage {

    /// 破壞裝置上的共用資料庫；先結束使用它的啟動
    ///
    /// - Parameter device: 要破壞的裝置
    /// - Throws: 讀寫檔案或執行指令失敗時丟出錯誤
    func apply(to device: MigrationTestDevice) throws {
        switch self {
        case .directoryRemoved:
            try FileManager.default.removeItem(at: device.locations.sharedDatabaseDirectory)

        case .contentReplaced:
            try device.damageSharedDatabase()

        case .statusUnreadable:
            try device.makeSharedStatusUnreadable()

        case .freePageCountChanged:
            // 內容要先全部寫回主檔，直接改檔案才不會被 WAL 蓋掉
            try device.executeOnSharedDatabase("PRAGMA journal_mode = DELETE")
            let file = try FileHandle(forUpdating: device.sharedDatabaseURL)
            try file.seek(toOffset: 36)
            try file.write(contentsOf: Data([0, 0, 0, 5]))
            try file.close()

        case .schemaVersionRaised:
            try device.executeOnSharedDatabase("PRAGMA user_version = 99")

        case .completionMarkerRemoved:
            try device.setSharedMeta("importCompletedAt", to: nil)

        case .ordersRemoved:
            try device.executeOnSharedDatabase("DELETE FROM LedgerOrder")
        }
    }
}
