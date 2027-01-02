//
//  LaunchFileLocations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation

/// 帳本、照片與啟動準備的檔案在 Application Support 的位置
struct LaunchFileLocations: Equatable, Sendable {

    // MARK: - Properties

    /// 放這些檔案的目錄，正式 App 是 Application Support
    let rootDirectory: URL
}

// MARK: - Computed Properties

extension LaunchFileLocations {

    /// 帳本的目錄；移開帳本時整個目錄一起改名，其他檔案不放在這裡
    var databaseDirectory: URL {
        rootDirectory.appending(path: "BuyLedger-shared", directoryHint: .isDirectory)
    }

    /// 訂單照片的目錄；在帳本的目錄裡，移開時才會跟著帳本走
    var photosDirectory: URL {
        databaseDirectory.appending(path: "OrderPhotos", directoryHint: .isDirectory)
    }

    /// 啟動紀錄；和帳本一起進裝置備份，還原後才是同一個時間點的內容
    var recordFile: URL {
        rootDirectory.appending(path: "BuyLedger-launch.json", directoryHint: .notDirectory)
    }

    /// 放被移開的帳本的目錄，每一份是一個以時間命名的子目錄
    var movedAsideDirectory: URL {
        rootDirectory.appending(path: "LedgerMovedAside", directoryHint: .isDirectory)
    }
}
