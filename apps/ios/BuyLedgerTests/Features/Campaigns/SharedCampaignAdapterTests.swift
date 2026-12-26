//
//  SharedCampaignAdapterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `SharedCampaignAdapter` 的單元測試，使用真的共用資料庫
struct SharedCampaignAdapterTests {

    /// 驗證儲存的開團讀回來每個欄位都相同，依開團日期由新到舊
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveCampaign_新增與更新_讀回相同的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            let settledCampaign = Campaign(
                id: "C1",
                name: "三月團",
                openDate: Date(timeIntervalSince1970: 1_775_001_600.123),
                closeDate: Date(timeIntervalSince1970: 1_775_779_200),
                status: .closed,
                settledDate: Date(timeIntervalSince1970: 1_777_507_200),
                notes: "已結算"
            )
            let ongoingCampaign = Campaign(
                id: "C2",
                name: "四月團",
                openDate: Date(timeIntervalSince1970: 1_777_507_200),
                closeDate: nil,
                status: .ongoing,
                settledDate: nil,
                notes: ""
            )
            try await service.saveCampaign(Campaign.fixture(id: "C1", name: "更新之前"))

            // When
            try await service.saveCampaign(settledCampaign)
            try await service.saveCampaign(ongoingCampaign)
            let campaigns = try await service.fetchCampaigns()

            // Then
            #expect(campaigns == [ongoingCampaign, settledCampaign])
        }
    }

    /// 驗證改名時訂單上的開團名稱一起更新
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func renameCampaign_訂單使用舊名稱_一起更新() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            let orders = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            try await service.saveCampaign(Campaign.fixture(id: "C1", name: "四月團"))
            try await orders.upsertOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", campaignNames: ["四月團", "其他團"])
            )

            // When
            try await service.renameCampaign(Campaign.fixture(id: "C1", name: "五月團"), "四月團")
            let campaigns = try await service.fetchCampaigns()
            let savedOrders = try await orders.fetchOrders()

            // Then
            #expect(campaigns.map(\.name) == ["五月團"])
            #expect(savedOrders.map(\.campaignNames) == [["五月團", "其他團"]])
        }
    }

    /// 驗證刪除開團時移除訂單上的名稱與提醒，並交回行事曆事件
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func removeCampaign_有提醒的開團_交回行事曆事件並清理訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            let orders = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            let link = CampaignReminderLink(
                eventIdentifier: "E1",
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_001_600)
            )
            try await service.saveCampaign(Campaign.fixture(id: "C1", name: "四月團"))
            try await service.saveCampaign(Campaign.fixture(id: "C2", name: "五月團"))
            try await service.saveReminderLink("C1", link)
            try await orders.upsertOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", campaignNames: ["四月團", "五月團"])
            )

            // When
            let eventIdentifier = try await service.removeCampaign("C1", "四月團")
            let missingEventIdentifier = try await service.removeCampaign("C2", "五月團")
            let campaigns = try await service.fetchCampaigns()
            let links = try await service.fetchReminderLinks()
            let savedOrders = try await orders.fetchOrders()

            // Then
            #expect(eventIdentifier == "E1")
            #expect(missingEventIdentifier == nil)
            #expect(campaigns == [])
            #expect(links == [:])
            #expect(savedOrders.map(\.campaignNames) == [[]])
        }
    }

    /// 驗證提醒可以新增、更新與刪除，讀回相同的時間
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveReminderLink_新增更新與刪除_讀回目前的提醒() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            let firstLink = CampaignReminderLink(
                eventIdentifier: "E1",
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_001_600)
            )
            let updatedLink = CampaignReminderLink(
                eventIdentifier: "E2",
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_779_200)
            )
            try await service.saveCampaign(Campaign.fixture(id: "C1", name: "四月團"))
            try await service.saveCampaign(Campaign.fixture(id: "C2", name: "五月團"))

            // When
            try await service.saveReminderLink("C1", firstLink)
            try await service.saveReminderLink("C2", firstLink)
            try await service.saveReminderLink("C1", updatedLink)
            try await service.removeReminderLink("C2")
            try await service.removeReminderLink("不存在")
            let links = try await service.fetchReminderLinks()

            // Then
            #expect(links == ["C1": updatedLink])
        }
    }

    // spectra-scenario: shared-ledger-database / Saving an unchanged campaign from Swift during Phase 4
    /// 驗證日期換算成 Swift 再換回來少 1 毫秒的開團原樣存回時成功，資料庫保存的日期不變
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveCampaign_日期換算少一毫秒_原樣存回後日期不變() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            let ledger = KotlinReference(environment.object.campaignLedger())
            // 這個時間換成 `Date` 再換回毫秒會少 1
            let openDateEpochMillis: Int64 = 2_148_759_336_265
            _ = try await ledger.object.saveCampaign(
                campaign: SharedData.RawCampaign(
                    id: "C1",
                    name: "四月團",
                    openDateEpochMillis: openDateEpochMillis,
                    closeDateEpochMillis: nil,
                    status: CampaignStatus.ongoing.rawValue,
                    settledDateEpochMillis: nil,
                    notes: ""
                ),
                base: nil
            )
            let campaign = try #require(try await service.fetchCampaigns().first)

            // When
            try await service.saveCampaign(campaign)
            let stored = try await ledger.object.fetchCampaigns()

            // Then
            #expect(EpochMilliseconds(campaign.openDate).value == openDateEpochMillis - 1)
            guard case .loaded(let loaded) = stored.sealedType() else {
                Issue.record("讀不到開團")
                return
            }
            #expect(loaded.value.campaigns.map(\.openDateEpochMillis) == [openDateEpochMillis])
        }
    }

    /// 驗證兩次呼叫之間開團在別處改過名時，以目前的內容當基底寫入，訂單換掉目前的名稱
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func renameCampaign_呼叫之間已經改名_以目前的內容當基底() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            let otherWriter = SharedCampaignAdapter(environment: environment).service
            let orders = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            try await service.saveCampaign(.fixture(id: "C1", name: "四月團"))
            try await orders.upsertOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", campaignNames: ["四月團"])
            )
            try await otherWriter.renameCampaign(.fixture(id: "C1", name: "五月團"), "四月團")

            // When
            try await service.renameCampaign(.fixture(id: "C1", name: "六月團"), "四月團")
            let campaigns = try await service.fetchCampaigns()
            let savedOrders = try await orders.fetchOrders()

            // Then
            #expect(campaigns.map(\.name) == ["六月團"])
            #expect(savedOrders.map(\.campaignNames) == [["六月團"]])
        }
    }

    /// 驗證要改名的開團已經刪除時回報寫入失敗，也不新增開團
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func renameCampaign_開團已經不存在_回報寫入失敗() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service
            try await service.saveCampaign(.fixture(id: "C1", name: "四月團"))
            _ = try await service.removeCampaign("C1", "四月團")

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await service.renameCampaign(.fixture(id: "C1", name: "五月團"), "四月團")
            }

            // Then
            #expect(error?.resultCode == "missingItem")
            #expect(try await service.fetchCampaigns() == [])
        }
    }

    /// 驗證所在的工作被取消時照樣寫完並回報成功
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveCampaign_所在的工作被取消_照樣寫完() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service

            // When
            let task = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                try await service.saveCampaign(.fixture(id: "C1", name: "四月團"))
            }
            try await task.value

            // Then
            #expect(try await service.fetchCampaigns().map(\.id) == ["C1"])
        }
    }

    /// 驗證資料庫沒有開啟時讀取與寫入都失敗，錯誤的種類和 SwiftData 相同
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func service_資料庫沒有開啟_回報無法使用() async throws {
        try await SharedLedgerTestSupport.withMirroring { _, environment in
            // Given
            let service = SharedCampaignAdapter(environment: environment).service

            // When
            let errors = [
                await #expect(throws: PersistenceError.self) {
                    try await service.fetchCampaigns()
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.fetchReminderLinks()
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.saveCampaign(Campaign.fixture(id: "C1", name: "四月團"))
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.removeCampaign("C1", "四月團")
                },
            ]

            // Then
            #expect(
                errors.map { $0?.resultCode } == Array(repeating: "databaseUnavailable", count: 4)
            )
        }
    }
}
