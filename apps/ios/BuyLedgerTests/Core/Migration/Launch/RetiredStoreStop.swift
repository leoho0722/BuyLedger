//
//  RetiredStoreStop.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 使用者在復原畫面選了動作之後，App 在哪一步之後終止
enum RetiredStoreStop: CaseIterable, Sendable {

    /// 空白帳本：共用資料庫記下從空白開始之後，狀態檔還沒改寫
    case startedEmpty

    /// 空白帳本：狀態檔改以共用資料庫為主之後，共用資料庫還沒記下切換
    case emptyStateRewritten

    /// 再匯入：冷備份寫好之後，還沒開始匯入
    case backupWritten

    /// 再匯入：訂單寫好之後，還沒記下匯入完成
    case partlyImported

    /// 再匯入：匯入完成並確認兩邊相同之後，狀態檔還沒改寫
    case imported

    /// 再匯入：狀態檔改以共用資料庫為主之後，共用資料庫還沒記下切換
    case importStateRewritten
}

// MARK: - Computed Properties

extension RetiredStoreStop {

    /// 使用者選的動作
    var resolution: LaunchResolution {
        switch self {
        case .startedEmpty, .emptyStateRewritten:
            .startEmpty

        case .backupWritten, .partlyImported, .imported, .importStateRewritten:
            .importRetiredStore
        }
    }

    /// 終止時狀態檔是否已經以共用資料庫為主，下次啟動直接顯示主內容
    var isStateRewritten: Bool {
        self == .emptyStateRewritten || self == .importStateRewritten
    }

    /// 全部做完之後移開保留的共用資料庫有幾份；匯入到一半的那一份不清空，也移開保留
    var movedAsideCount: Int {
        self == .partlyImported ? 2 : 1
    }

    /// 全部做完之後匯入執行過幾次，包含第一次切換；已經匯入完成時只比對
    var importCount: Int {
        switch self {
        case .startedEmpty, .emptyStateRewritten:
            1

        case .backupWritten, .imported, .importStateRewritten:
            2

        case .partlyImported:
            3
        }
    }
}

// MARK: - Internal Method

extension RetiredStoreStop {

    /// 啟動、選擇動作，並在這一步之後結束這次啟動
    ///
    /// 匯入失敗時會清空已經寫好的訂單，終止時不會，所以匯入到一半的情況由刪掉完成標記得到
    ///
    /// - Parameters:
    ///   - device: 顯示復原畫面的裝置，SwiftData 有幣別快取，複製時才會寫入
    ///   - time: 啟動的時間
    /// - Throws: 讀寫任何一個資料庫失敗時丟出錯誤
    func interruptResolution(on device: MigrationTestDevice, at time: Date) async throws {
        try obstruct(device)
        let launch = await device.launch(at: time)
        switch self {
        case .startedEmpty:
            #expect(await launch.operations.ledger.markStartedEmpty())

        case .backupWritten:
            #expect(LegacyStoreBackup(storeFile: launch.operations.importer.storeFile).write())

        case .emptyStateRewritten, .partlyImported, .imported, .importStateRewritten:
            _ = await launch.perform(.resolveBlock(resolution, reason: .legacyStoreRetired))
        }
        try await launch.terminate()
        try removeObstruction(from: device)
        if self == .partlyImported {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
    }
}

// MARK: - Private Method

private extension RetiredStoreStop {

    /// 要讓共用資料庫寫不進去的遷移欄位，不用時為 `nil`
    var rejectedMeta: String? {
        switch self {
        case .emptyStateRewritten, .importStateRewritten:
            "primarySwitchedAt"

        case .startedEmpty, .backupWritten, .partlyImported, .imported:
            nil
        }
    }

    /// 是否讓共用資料庫寫不進幣別快取，匯入完成之後就停下
    var rejectsCurrencies: Bool {
        self == .partlyImported || self == .imported
    }

    /// 讓下一步寫不進去
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 寫入共用資料庫失敗時丟出錯誤
    func obstruct(_ device: MigrationTestDevice) throws {
        if let rejectedMeta {
            try device.rejectSharedMeta(rejectedMeta)
        }
        if rejectsCurrencies {
            try device.rejectSharedCurrencies()
        }
    }

    /// 恢復成可以寫入
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 寫入共用資料庫失敗時丟出錯誤
    func removeObstruction(from device: MigrationTestDevice) throws {
        if let rejectedMeta {
            try device.acceptSharedMeta(rejectedMeta)
        }
        if rejectsCurrencies {
            try device.acceptSharedCurrencies()
        }
    }
}
