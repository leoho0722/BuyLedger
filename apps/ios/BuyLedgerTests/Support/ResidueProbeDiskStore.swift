//
//  ResidueProbeDiskStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 含探測模型的暫存磁碟資料庫與其目錄
struct ResidueProbeDiskStore: Sendable {

    // MARK: - Properties

    /// store 的檔名
    static let storeFileName = "BuyLedger.store"

    /// 測試用的 SwiftData 容器
    let container: ModelContainer

    /// 暫存 store 所在目錄
    let directoryURL: URL

    // MARK: - Init

    /// 使用測試自己建立的容器與目錄
    ///
    /// - Parameters:
    ///   - container: 測試用的 SwiftData 容器
    ///   - directoryURL: 暫存 store 所在目錄
    init(container: ModelContainer, directoryURL: URL) {
        self.container = container
        self.directoryURL = directoryURL
    }

    /// 建立包含有效既有資料的暫存磁碟 store，使用完要呼叫 `remove()`
    ///
    /// - Parameters:
    ///   - orders: 要先寫入 store 的訂單
    ///   - categories: 要先寫入 store 的類別名稱
    /// - Throws: 暫存目錄建立、`ModelContainer` 建立或初始 `ModelContext.save()` 失敗時丟出底層 API 錯誤
    init(orders: [LedgerOrder] = [], categories: [String] = []) throws {
        directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("BuyLedgerResidueProbe-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(
            url: directoryURL.appendingPathComponent(Self.storeFileName),
            cloudKitDatabase: .none
        )
        let schema = Schema([
            OrderRecord.self,
            CategoryRecord.self,
            PaymentMethodRecord.self,
            OrderSourceRecord.self,
            ReconciliationStatusRecord.self,
            FeeItemRecord.self,
            CampaignRecord.self,
            CampaignReminderRecord.self,
            ResidueProbeModels.ResidueProbeParent.self,
            ResidueProbeModels.ResidueProbeChild.self,
        ])
        container = try TestContainerCreationLock().withLock {
            try ModelContainer(for: schema, configurations: [configuration])
        }
        let context = ModelContext(container)
        for name in categories {
            context.insert(CategoryRecord(name: name))
        }
        for order in orders {
            context.insert(OrderRecord(order: order))
        }
        let parent = ResidueProbeModels.ResidueProbeParent(name: "fixture-parent")
        context.insert(parent)
        let child = ResidueProbeModels.ResidueProbeChild(name: "fixture-child")
        context.insert(child)
        child.parent = parent
        try context.save()
    }
}

// MARK: - Computed Properties

extension ResidueProbeDiskStore {

    /// 暫存 store 的檔案位置
    var storeURL: URL {
        directoryURL.appendingPathComponent(Self.storeFileName)
    }
}

// MARK: - Internal Method

extension ResidueProbeDiskStore {

    /// 建立使用這個 store 的資料庫
    ///
    /// - Returns: 使用同一個容器與 store 目錄的資料庫
    func makeDatabase() -> BuyLedgerDatabase {
        BuyLedgerDatabase(
            modelContainer: container,
            resolveStoreDirectory: { [directoryURL] in directoryURL }
        )
    }

    /// 刪除暫存 store 所在目錄；刪不掉時記錄測試失敗
    func remove() {
        TestFileItem(url: directoryURL).remove()
    }
}
