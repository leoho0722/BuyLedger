//
//  MigrationFileLocations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import OSLog

/// 資料遷移使用的檔案位置，全部放在同一個根目錄之下
struct MigrationFileLocations: Equatable, Sendable {

    /// 根目錄；正式執行是 `Application Support`，測試各自使用自己的目錄
    let rootDirectory: URL
}

// MARK: - Computed Properties

extension MigrationFileLocations {

    /// 切換之前使用的 SwiftData 資料庫檔案；檔案不在代表裝置上沒有 SwiftData 的資料
    var legacyStoreURL: URL {
        rootDirectory.appending(path: "BuyLedger.store")
    }

    /// 共用資料庫的目錄，移開時整個目錄一起改名
    var sharedDatabaseDirectory: URL {
        rootDirectory.appending(path: "BuyLedger-shared")
    }

    /// 訂單照片的目錄；在共用資料庫的目錄裡，移開時才會跟著資料庫走
    var photosDirectory: URL {
        sharedDatabaseDirectory.appending(path: "OrderPhotos")
    }

    /// 冷備份的目錄
    var backupsDirectory: URL {
        rootDirectory.appending(path: "MigrationBackups")
    }

    /// 移開保留的共用資料庫的目錄名開頭，之後接時間
    var movedAsideDirectoryPrefix: String {
        "BuyLedger-shared-retired-"
    }
}

// MARK: - Internal Method

extension MigrationFileLocations {

    /// 列出移開保留的共用資料庫
    ///
    /// - Returns: 目錄名，不保證順序；讀不到根目錄時為 `nil`
    func movedAsideDirectoryNames() -> [String]? {
        do {
            return try FileManager.default
                .contentsOfDirectory(atPath: rootDirectory.path)
                .filter { $0.hasPrefix(movedAsideDirectoryPrefix) }
        } catch {
            AppLogger.persistence.error("讀不到遷移目錄：\(String(describing: error))")
            return nil
        }
    }
}
