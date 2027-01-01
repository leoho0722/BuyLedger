//
//  LegacyCampaignReaderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 讀取 SwiftData 開團與行事曆提醒的單元測試，涵蓋狀態的解碼與排序
struct LegacyCampaignReaderTests {

    // MARK: - Properties

    /// 只在記憶體內的資料庫的建立方式
    private let databaseSupport = BuyLedgerDatabaseTestSupport()

    // spectra-scenario: persistence-error-contract / An unknown campaign status fails the read
    /// 驗證開團狀態原始值無法解碼時，讀取丟出 `.fetchFailed`，底層 `RecordDecodingError` 保留實體、識別值、欄位與原始值
    ///
    /// - Throws: 資料寫入失敗時丟出 `PersistenceError.saveFailed(underlying:)`；
    ///   `fetchCampaigns` 沒有丟出錯誤、錯誤不是 `.fetchFailed`，或底層錯誤不是
    ///   `RecordDecodingError` 時由 `#require` 丟出測試斷言錯誤
    @Test
    func fetchCampaigns_狀態無法解碼_保留四個診斷欄位() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let record = CampaignRecord(
                campaign: Campaign.fixture(
                    id: "campaign-001",
                    name: "測試開團",
                    openDate: Date(timeIntervalSince1970: 1_775_779_200)
                )
            )
            record.statusRaw = "legacy-status"
            context.insert(record)
        }
        let reader = LegacyCampaignReader(database: database)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await reader.fetchCampaigns()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualUnderlying: (any Error & Sendable)?
        switch error {
        case .fetchFailed(let underlying):
            actualUnderlying = underlying

        case .saveFailed, .containerCreationFailed:
            actualUnderlying = nil
        }
        let underlying = try #require(actualUnderlying)
        let decodingError = try #require(underlying as? RecordDecodingError)
        #expect(decodingError.entity == "CampaignRecord")
        #expect(decodingError.identifier == "campaign-001")
        #expect(decodingError.field == "status")
        #expect(decodingError.rawValue == "legacy-status")
    }

    // spectra-scenario: persistence-error-contract / Known raw values convert unchanged
    /// 驗證合法的開團狀態原始值讀取後，還原為相同的領域值，進行中與已結束各自對應正確
    ///
    /// - Throws: 資料寫入失敗時丟出 `PersistenceError.saveFailed(underlying:)`；
    ///   資料讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    @Test
    func fetchCampaigns_合法狀態原始值_還原相同領域值() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let ongoingCampaign = CampaignRecord(
                campaign: Campaign.fixture(
                    id: "campaign-ongoing",
                    name: "測試開團",
                    openDate: Date(timeIntervalSince1970: 1_775_779_200)
                )
            )
            ongoingCampaign.statusRaw = "ongoing"
            let closedCampaign = CampaignRecord(
                campaign: Campaign.fixture(
                    id: "campaign-closed",
                    name: "測試開團",
                    openDate: Date(timeIntervalSince1970: 1_775_779_200),
                    status: .closed
                )
            )
            closedCampaign.statusRaw = "closed"
            context.insert(ongoingCampaign)
            context.insert(closedCampaign)
        }
        let reader = LegacyCampaignReader(database: database)

        // When
        let campaigns = try await reader.fetchCampaigns()

        // Then
        let campaignStatuses = Dictionary(
            uniqueKeysWithValues: campaigns.map { ($0.id, $0.status) }
        )
        #expect(campaignStatuses["campaign-ongoing"] == .ongoing)
        #expect(campaignStatuses["campaign-closed"] == .closed)
    }

    /// 驗證全新資料庫不預先帶入任何開團，讀取回傳空陣列
    ///
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    @Test
    func fetchCampaigns_全新資料庫_回傳空陣列() async throws {
        // Given
        let reader = LegacyCampaignReader(database: databaseSupport.makeInMemoryDatabase())

        // When
        let campaigns = try await reader.fetchCampaigns()

        // Then
        #expect(campaigns.isEmpty)
    }

    // spectra-scenario: ledger-read-order / Campaigns opened on the same date
    /// 驗證開團依開團日期由新到舊排列，日期相同時依編號的位元組順序排列，與寫入先後無關
    ///
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`；
    ///   儲存失敗時丟出 `PersistenceError.saveFailed(underlying:)`
    @Test
    func fetchCampaigns_日期不同與相同_依日期再依編號排列() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        let sameDateCampaigns = ["campaign-2", "b", "campaign-10", "A"].map { id in
            Campaign.fixture(
                id: id,
                name: "團 \(id)",
                openDate: Date(timeIntervalSince1970: 1_775_779_200)
            )
        }
        let laterCampaign = Campaign.fixture(
            id: "z",
            name: "五月團",
            openDate: Date(timeIntervalSince1970: 1_777_507_200)
        )
        try await LegacyStoreTestWriter(database: database)
            .putCampaigns(sameDateCampaigns + [laterCampaign])

        // When
        let campaigns = try await LegacyCampaignReader(database: database).fetchCampaigns()

        // Then
        #expect(campaigns.map(\.id) == ["z", "A", "b", "campaign-10", "campaign-2"])
    }

    /// 驗證行事曆提醒以開團編號讀出，事件識別值與提醒時間和寫入時相同
    ///
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`；
    ///   儲存失敗時丟出 `PersistenceError.saveFailed(underlying:)`
    @Test
    func fetchReminderLinks_兩筆開團都有提醒_以開團編號讀出() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        let writer = LegacyStoreTestWriter(database: database)
        let links = [
            "C1": CampaignReminderLink(
                eventIdentifier: "EVT-1",
                reminderTimestamp: Date(timeIntervalSince1970: 1_776_675_600)
            ),
            "C2": CampaignReminderLink(
                eventIdentifier: "EVT-2",
                reminderTimestamp: Date(timeIntervalSince1970: 1_777_226_400)
            ),
        ]
        for (campaignID, link) in links {
            try await writer.putReminderLink(link, forCampaign: campaignID)
        }

        // When
        let storedLinks = try await LegacyCampaignReader(database: database).fetchReminderLinks()

        // Then
        #expect(storedLinks == links)
    }
}
