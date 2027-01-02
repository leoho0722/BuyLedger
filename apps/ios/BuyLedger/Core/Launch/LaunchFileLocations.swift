//
//  LaunchFileLocations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation

/// 啟動準備使用的檔案在 Application Support 的位置；都在帳本的目錄之外，移開帳本時不會一起移走
struct LaunchFileLocations: Sendable {

    // MARK: - Properties

    /// 放這些檔案的目錄，正式 App 是 Application Support
    let rootDirectory: URL
}

// MARK: - Computed Properties

extension LaunchFileLocations {

    /// 啟動紀錄；和帳本一起進裝置備份，還原後才是同一個時間點的內容
    var recordFile: URL {
        rootDirectory.appending(path: "BuyLedger-launch.json", directoryHint: .notDirectory)
    }

    /// 放被移開的帳本的目錄，每一份是一個以時間命名的子目錄
    var movedAsideDirectory: URL {
        rootDirectory.appending(path: "LedgerMovedAside", directoryHint: .isDirectory)
    }
}
