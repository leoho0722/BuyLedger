//
//  RepositoryScenarioRunner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 以正式的三個 Service 執行對照檔的操作
struct RepositoryScenarioRunner {

    // MARK: - Properties

    /// 訂單的讀寫
    let orderService: OrderService

    /// 開團的讀寫
    let campaignService: CampaignService

    /// 主檔的讀寫
    let lookupService: LookupService
}

// MARK: - Init

extension RepositoryScenarioRunner {

    /// 建立只讀寫同一個 SwiftData 資料庫的三個 Service；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter container: 要讀寫的資料庫
    init(container: ModelContainer) {
        let database = BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory)
        self.init(
            orderService: OrderServiceTestSupport.makeService(database: database),
            campaignService: CampaignServiceTestSupport.makeService(database: database),
            lookupService: LookupServiceTestSupport.makeService(database: database)
        )
    }
}

// MARK: - Internal Method

extension RepositoryScenarioRunner {

    /// 執行一個操作
    ///
    /// - Parameter operation: 操作
    /// - Returns: 操作的回傳內容
    /// - Throws: 資料庫無法讀寫時拋出錯誤
    func run(_ operation: RepositoryOperation) async throws -> RepositoryResult {
        switch operation {
        case .fetchOrders:
            return orders(try await orderService.fetchOrders())

        case .createOrder(let order):
            return try await catchingCollision { () throws(OrderError) in
                try await orderService.createOrder(order.ledgerOrder)
            }

        case .saveOrder(let order):
            let base = try await storedOrders([order.id])[0]
            try await orderService.saveOrder(order.ledgerOrder, base)
            return .completed

        case .updateStatus(let ids, let status):
            let seenOrders = try await storedOrders(ids).map { SeenOrder($0) }
            return orders(try await orderService.updateStatus(seenOrders, status))

        case .updateReceiptStatus(let id, let status):
            let seenOrder = SeenOrder(try await storedOrders([id])[0])
            return orders(try await orderService.updateReceiptStatus(seenOrder, status))

        case .fetchOrderPhotos(let id):
            return .photos(sha256: try await orderService.fetchOrderPhotos(id).map(\.sha256))

        case .saveOrderPersistingPhotos(let order):
            let base = try await storedOrders([order.id])[0]
            try await orderService.saveOrderPersistingPhotos(order.ledgerOrder, base)
            return .completed

        case .removeOrder(let id):
            try await orderService.removeOrder(id)
            return .completed

        case .mergeOrders(let newOrder, let consumedIDs):
            let sources = try await storedOrders(consumedIDs)
            return try await catchingCollision { () throws(OrderError) in
                try await orderService.mergeOrders(newOrder.ledgerOrder, sources)
            }

        case .fetchCampaigns:
            return .campaigns(
                lines: try await campaignService.fetchCampaigns().map {
                    DatasetLine(LegacyCampaign(CampaignRecord(campaign: $0))).text
                }
            )

        case .saveCampaign(let campaign):
            try await campaignService.saveCampaign(campaign.campaign)
            return .completed

        case .removeCampaign(let id, let name):
            let eventIdentifier = try await campaignService.removeCampaign(id, name)
            return .campaignRemoved(eventIdentifiers: eventIdentifier.map { [$0] } ?? [])

        case .renameCampaign(let campaign, let previousName):
            try await campaignService.renameCampaign(campaign.campaign, previousName)
            return .completed

        case .fetchReminderLinks:
            return .reminderLinks(
                lines: reminderLines(try await campaignService.fetchReminderLinks())
            )

        case .saveReminderLink(let link):
            try await campaignService.saveReminderLink(
                link.campaignID,
                CampaignReminderLink(
                    eventIdentifier: link.eventIdentifier,
                    reminderTimestamp: link.reminderTimestampEpochMillis.date
                )
            )
            return .completed

        case .removeReminderLink(let campaignID):
            try await campaignService.removeReminderLink(campaignID)
            return .completed

        case .fetchCatalog:
            let result = await lookupService.fetchCatalog()
            guard result.failedKinds.isEmpty else {
                throw ParityFixtureError.invalidInput(reason: "主檔讀取失敗：\(result.failedKinds)")
            }
            return .catalog(content: RepositoryResult.Catalog(result.catalog))

        case .addItem(let kind, let name, let flags):
            let addition = LookupItemAddition(name: name, flags: flags)
            return catalog(try await lookupService.addItem(kind.lookupKind, addition))

        case .removeItem(let kind, let name):
            return catalog(try await lookupService.removeItem(kind.lookupKind, name))

        case .renameItem(let kind, let oldName, let newName):
            let rename = LookupItemRename(oldName: oldName, newName: newName)
            let result = try await lookupService.renameItem(kind.lookupKind, rename)
            return result.map(catalog) ?? .unchanged

        case .countOrders(let paymentMethod):
            return .count(value: try await lookupService.countOrders(paymentMethod))

        case .applyPaymentMethodEdit(let originalName, let newName, let flags):
            return RepositoryResult(
                try await lookupService.applyPaymentMethodEdit(originalName, newName, flags)
            )

        case .addFeeItem(let feeItem):
            return RepositoryResult(try await lookupService.addFeeItem(feeItem.feeItemInfo))

        case .removeFeeItem(let name):
            return catalog(try await lookupService.removeFeeItem(name))

        case .updateFeeItem(let originalName, let edited, let onCollision):
            return RepositoryResult(
                try await lookupService.updateFeeItem(
                    originalName,
                    edited.feeItemInfo,
                    onCollision.policy
                )
            )

        case .updateOrderSource(let originalName, let edited, let onCollision):
            return RepositoryResult(
                try await lookupService.updateOrderSource(
                    originalName,
                    edited.orderSourceInfo,
                    onCollision.policy
                )
            )

        case .addAcceptedPaymentMethod(let orderSourceName, let name, let flags):
            let addition = LookupItemAddition(name: name, flags: flags)
            return catalog(
                try await lookupService.addAcceptedPaymentMethod(orderSourceName, addition)
            )
        }
    }
}

// MARK: - Private Method

private extension RepositoryScenarioRunner {

    /// 讀取目前保存的訂單，作為寫入的基底
    ///
    /// - Parameter ids: 訂單編號
    /// - Returns: 不含照片的訂單，依 `ids` 的順序
    /// - Throws: 資料庫無法讀取，或有編號不存在時拋出錯誤
    func storedOrders(_ ids: [String]) async throws -> [LedgerOrder] {
        let allOrders = try await orderService.fetchOrders()
        return try ids.map { id in
            guard let order = allOrders.first(where: { $0.id == id }) else {
                throw ParityFixtureError.invalidInput(reason: "找不到訂單 \(id)")
            }
            return order
        }
    }

    /// 只回傳訂單的結果
    ///
    /// - Parameter orders: 訂單
    /// - Returns: 每筆訂單一行
    func orders(_ orders: [LedgerOrder]) -> RepositoryResult {
        .orders(
            lines: orders.map {
                DatasetLine(LegacyOrder(includingPhotoHashes: OrderRecord(order: $0))).text
            }
        )
    }

    /// 執行會檢查編號的寫入，編號已存在時轉成結果
    ///
    /// - Parameter write: 寫入
    /// - Returns: 寫入完成或編號已存在
    /// - Throws: 資料庫無法讀寫時拋出錯誤
    func catchingCollision(
        _ write: () async throws(OrderError) -> Void
    ) async throws -> RepositoryResult {
        do throws(OrderError) {
            try await write()
            return .completed
        } catch .identifierCollision(let id) {
            return .identifierCollision(id: id)
        }
    }

    /// 只回傳主檔的結果
    ///
    /// - Parameter catalog: 主檔
    /// - Returns: 結果
    func catalog(_ catalog: LookupCatalog) -> RepositoryResult {
        .catalog(content: RepositoryResult.Catalog(catalog))
    }

    /// 行事曆提醒的每一行，依開團識別碼排序
    ///
    /// - Parameter links: 以開團識別碼為鍵的提醒
    /// - Returns: 每個提醒一行
    func reminderLines(_ links: [String: CampaignReminderLink]) -> [String] {
        links
            .sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
            .map { campaignID, link in
                DatasetLine(
                    LegacyReminderLink(
                        campaignID: campaignID,
                        eventIdentifier: link.eventIdentifier,
                        reminderTimestamp: link.reminderTimestamp
                    )
                ).text
            }
    }
}
