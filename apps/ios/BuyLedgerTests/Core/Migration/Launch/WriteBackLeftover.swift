//
//  WriteBackLeftover.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 仍會寫回 SwiftData 的版本切換之後留下的紀錄，用來把裝置改成第一次啟動不寫回的版本之前的樣子
struct WriteBackLeftover: Sendable {

    // MARK: - Properties

    /// 序號檔的內容，沒有序號檔時為 `nil`
    var sequences: MigrationSequences? = MigrationSequences(writeIntent: 7, secondaryApplied: 7)

    /// 最後一次比對相同的時間，預設在切換的一小時後
    var lastMatchedAt = MigrationTestDevice.switchTime.addingTimeInterval(3_600)

    /// 沒有做完的寫回使用的冷備份名稱，沒有時為 `nil`
    var unfinishedLandingBackupName: String?

    /// 是否留著之前記下的退役；已經退役的裝置裝回仍會寫回的版本時才會是這樣
    var keepsRetirement = false
}

// MARK: - Internal Method

extension WriteBackLeftover {

    /// 改寫已經切換、沒有啟動中的裝置
    ///
    /// - Parameter device: 已經切換的裝置
    /// - Throws: 讀寫狀態檔、序號檔或共用資料庫失敗時丟出錯誤
    func apply(to device: MigrationTestDevice) throws {
        if !keepsRetirement {
            try device.setStateFields([
                .writeBackStoppedAt: nil,
                .legacyStoreRetiredAt: nil,
                .legacyDataThrough: nil,
            ])
            for key in ["writeBackStoppedAt", "legacyStoreRetiredAt", "legacyDataThrough"] {
                try device.setSharedMeta(key, to: nil)
            }
        }
        try device.setSharedMeta(
            "shadowLastCheckAt",
            to: String(EpochMilliseconds(lastMatchedAt).value)
        )
        try device.setSharedMeta("shadowLastCheckResult", to: "matched")
        try device.setSharedMeta("shadowCheckCount", to: "3")
        try device.setSharedMeta("landingBackupName", to: unfinishedLandingBackupName)
        if let sequences {
            try MigrationStateStoreTestSupport.writeSequences(
                sequences,
                in: device.locations.rootDirectory
            )
        }
    }
}
