//
//  TemporaryLedgerDirectory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import Foundation

@testable import BuyLedger

/// 一個測試自己的暫存目錄，放帳本與啟動準備的檔案
struct TemporaryLedgerDirectory {

    // MARK: - Properties

    /// 各檔案在暫存目錄裡的位置
    let locations: LaunchFileLocations

    // MARK: - Init

    /// 建立暫存目錄
    ///
    /// - Throws: 目錄建立失敗時丟出錯誤
    init() throws {
        locations = LaunchFileLocations(
            rootDirectory: .temporaryDirectory.appending(path: "ledger-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: locations.rootDirectory,
            withIntermediateDirectories: true
        )
    }
}

// MARK: - Internal Method

extension TemporaryLedgerDirectory {

    /// 使用這個目錄的共用物件設定
    ///
    /// - Parameter clockEpochMillis: 固定的現在時間；`nil` 時使用系統時間
    /// - Returns: 傳給 `makeSharedEnvironment` 的設定
    func configuration(clockEpochMillis: Int64? = nil) -> SharedConfiguration {
        SharedConfiguration(
            databaseDirectory: locations.databaseDirectory.path,
            photosDirectory: locations.photosDirectory.path,
            clockEpochMillis: clockEpochMillis,
            allowsCustomAIModels: false
        )
    }

    /// 刪除暫存目錄；先關閉使用它的共用物件
    ///
    /// - Throws: 刪除失敗時丟出錯誤
    func remove() throws {
        try FileManager.default.removeItem(at: locations.rootDirectory)
    }
}
