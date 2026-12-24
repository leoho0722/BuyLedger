//
//  MigrationFileLocations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 資料遷移使用的檔案位置，全部放在同一個根目錄之下
struct MigrationFileLocations: Equatable, Sendable {

    /// 根目錄；正式執行是 `Application Support`，測試各自使用自己的目錄
    let rootDirectory: URL
}

// MARK: - Computed Properties

extension MigrationFileLocations {

    /// 正式執行的位置
    static var production: Self {
        Self(rootDirectory: .applicationSupportDirectory)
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
