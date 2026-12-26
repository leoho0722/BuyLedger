//
//  CampaignWriteBackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignWriteBack` 的單元測試，操作由真的共用資料庫交出
struct CampaignWriteBackTests {

    /// 驗證每一種寫入在 SwiftData 重做之後，開團、提醒與訂單上的名稱都和共用資料庫相同
    ///
    /// - Parameter write: 要執行的寫入
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test(arguments: Write.allCases)
    func replay_每一種寫入_SwiftData和共用資料庫相同(write: Write) async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedCampaignTestAccess(environment: environment).service
            let sharedOrders = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
                .service
            let legacy = CampaignService.swiftData(database: database)
            try await shared.saveCampaign(.fixture(id: "C1", name: "四月團", notes: "原本的備註"))
            try await shared.saveReminderLink("C1", makeLink("E1"))
            try await sharedOrders.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", campaignNames: ["四月團", "其他團"])
            )

            // When
            try await write.perform(with: shared)
            let writeBack = LedgerWriteBack(database: database)
            var outcomes: [MirroredWriteOutcome] = []
            for operation in recorder.operations {
                outcomes.append(await writeBack.replay(operation.object))
            }

            // Then
            #expect(try lastWrite(of: recorder) == write)
            #expect(outcomes == [.same, .same, .same, .same])
            let campaigns = try await shared.fetchCampaigns()
            let links = try await shared.fetchReminderLinks()
            let orders = try await sharedOrders.fetchOrders()
            #expect(try await legacy.fetchCampaigns() == campaigns)
            #expect(try await legacy.fetchReminderLinks() == links)
            #expect(try await OrderService.swiftData(database: database).fetchOrders() == orders)
        }
    }

    /// 驗證刪除時兩邊的行事曆事件不同，記為不同
    ///
    /// - Throws: 使用資料庫失敗時丟出錯誤
    @Test
    func replay_刪除時行事曆事件不同_記為不同() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let legacy = CampaignService.swiftData(database: database)
        try await legacy.saveCampaign(.fixture(id: "C1", name: "四月團"))
        try await legacy.saveReminderLink("C1", makeLink("E2"))
        let operation = SharedData.CampaignWriteBackOperation.Remove(
            campaignId: "C1",
            campaignName: "四月團",
            eventIdentifier: "E1"
        )

        // When
        let outcome = await CampaignWriteBack(database: database).replay(operation)

        // Then
        let difference = ReturnedContentDifference(
            legacyCode: "succeeded",
            sharedCode: "succeeded",
            fieldNames: ["eventIdentifier"]
        )
        #expect(outcome == .different(difference))
        #expect(try await legacy.fetchCampaigns() == [])
    }

    /// 驗證有讀不懂的值時不重做，SwiftData 不變
    ///
    /// - Throws: 使用資料庫失敗時丟出錯誤
    @Test
    func replay_狀態讀不懂_結果不明而且SwiftData不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let operation = SharedData.CampaignWriteBackOperation.Save(
            campaign: SharedData.RawCampaign(
                id: "C1",
                name: "四月團",
                openDateEpochMillis: 0,
                closeDateEpochMillis: nil,
                status: "unknown",
                settledDateEpochMillis: nil,
                notes: ""
            )
        )

        // When
        let outcome = await CampaignWriteBack(database: database).replay(operation)

        // Then
        #expect(outcome == .unknown)
        #expect(try await CampaignService.swiftData(database: database).fetchCampaigns() == [])
    }
}

// MARK: - Nested Types

extension CampaignWriteBackTests {

    /// 每一種寫回操作各一個
    enum Write: CaseIterable, Sendable {

        /// 儲存開團
        case save

        /// 刪除開團
        case remove

        /// 開團改名
        case rename

        /// 儲存提醒
        case saveReminderLink

        /// 移除提醒
        case removeReminderLink
    }
}

private extension CampaignWriteBackTests.Write {

    /// 對應的寫回操作；新增操作時編譯會失敗，要同時加上測試
    ///
    /// - Parameter operation: 共用資料庫交出的操作
    init(_ operation: SharedData.CampaignWriteBackOperation_SealedType) {
        switch operation {
        case .save:
            self = .save

        case .remove:
            self = .remove

        case .rename:
            self = .rename

        case .saveReminderLink:
            self = .saveReminderLink

        case .removeReminderLink:
            self = .removeReminderLink
        }
    }

    /// 執行這個寫入；資料庫裡已經有帶提醒的開團 `C1`，以及使用它的訂單
    ///
    /// - Parameter service: 要呼叫的開團 Service
    /// - Throws: Service 丟出的錯誤
    func perform(with service: CampaignService) async throws {
        let edited = Campaign(
            id: "C1",
            name: "五月團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600.123),
            closeDate: Date(timeIntervalSince1970: 1_775_779_200),
            status: .closed,
            settledDate: Date(timeIntervalSince1970: 1_777_507_200),
            notes: "改過的備註"
        )
        switch self {
        case .save:
            try await service.saveCampaign(edited)

        case .remove:
            _ = try await service.removeCampaign("C1", "四月團")

        case .rename:
            try await service.renameCampaign(edited, "四月團")

        case .saveReminderLink:
            let link = CampaignReminderLink(
                eventIdentifier: "E2",
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_779_200.456)
            )
            try await service.saveReminderLink("C1", link)

        case .removeReminderLink:
            try await service.removeReminderLink("C1")
        }
    }
}

// MARK: - Private Method

private extension CampaignWriteBackTests {

    /// 建立提醒
    ///
    /// - Parameter eventIdentifier: 行事曆事件的識別碼
    /// - Returns: 提醒
    func makeLink(_ eventIdentifier: String) -> CampaignReminderLink {
        CampaignReminderLink(
            eventIdentifier: eventIdentifier,
            reminderTimestamp: Date(timeIntervalSince1970: 1_775_001_600)
        )
    }

    /// 最後一筆寫入的種類
    ///
    /// - Parameter recorder: 記下寫入的掛勾
    /// - Returns: 寫入的種類，不是開團的寫入時為 `nil`
    /// - Throws: 還沒有寫入時丟出錯誤
    func lastWrite(of recorder: WriteBackRecorder) throws -> Write? {
        let operation = try #require(recorder.operations.last)
        guard case .campaignWriteBackOperation(let campaignOperation) =
            operation.object.sealedType() else {
            return nil
        }
        return Write(campaignOperation)
    }
}
