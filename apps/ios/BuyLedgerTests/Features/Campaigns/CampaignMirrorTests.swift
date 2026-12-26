//
//  CampaignMirrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CampaignMirror` 的單元測試
struct CampaignMirrorTests {

    /// 驗證每一個寫入都以相同的參數先後在兩邊各執行一次，結果相同時照樣記錄
    ///
    /// - Parameters:
    ///   - operation: 要執行的寫入
    ///   - direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases, MirrorDirection.allCases)
    func service_每一個寫入_兩邊以相同的參數各執行一次(
        operation: WriteOperation,
        direction: MirrorDirection
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, writes in
            // Given
            let log = EventLog()
            let mirror = CampaignMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            try await operation.perform(with: mirror.service)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(log.events == direction.storeNames.map { "\($0) \(operation.event)" })
            #expect(
                writes.entries
                    == [MirroredWriteLog.Entry(operationName: operation.rawValue, outcome: .same)]
            )
        }
    }

    /// 驗證共用資料庫每次都失敗時，呼叫端照樣成功，並記下失敗的代碼
    ///
    /// - Parameter operation: 要執行的寫入
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases)
    func service_共用資料庫失敗_呼叫端不受影響(operation: WriteOperation) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            let log = EventLog()
            let failure = SharedLedgerError.failed(diagnosticCode: "SQLITE_FULL")
            let mirror = CampaignMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log, failure: failure),
                    mirroring: mirroring
                )
            )

            // When
            try await operation.perform(with: mirror.service)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "SQLITE_FULL",
                fieldNames: []
            )
            #expect(
                writes.entries == [
                    MirroredWriteLog.Entry(
                        operationName: operation.rawValue,
                        outcome: .different(difference)
                    ),
                ]
            )
        }
    }

    /// 驗證刪除開團時兩邊交回的行事曆事件不同會記為不同，呼叫端拿到 SwiftData 的結果
    ///
    /// - Throws: 建立或刪除暫存目錄失敗、或刪除開團失敗時丟出錯誤
    @Test
    func removeCampaign_兩邊的行事曆事件不同_記下欄位名稱() async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            var secondary = makeService("共用", log: EventLog())
            secondary.removeCampaign = { _, _ in nil }
            let mirror = CampaignMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: EventLog()),
                    shared: secondary,
                    mirroring: mirroring
                )
            )

            // When
            let eventIdentifier = try await mirror.service.removeCampaign("C1", "四月團")
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "succeeded",
                fieldNames: ["eventIdentifier"]
            )
            #expect(eventIdentifier == "E1")
            #expect(
                writes.entries == [
                    MirroredWriteLog.Entry(
                        operationName: "removeCampaign",
                        outcome: .different(difference)
                    ),
                ]
            )
        }
    }

    // spectra-scenario: shadow-dual-write / Reading after the switch
    /// 驗證讀取開團與提醒都只使用主要來源
    ///
    /// - Parameter direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func service_讀取_只使用主要來源(direction: MirrorDirection) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, writes in
            // Given
            let log = EventLog()
            let mirror = CampaignMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            _ = try await mirror.service.fetchCampaigns()
            _ = try await mirror.service.fetchReminderLinks()
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let primaryName = direction.storeNames[0]
            #expect(
                log.events == ["\(primaryName) fetchCampaigns", "\(primaryName) fetchReminderLinks"]
            )
            #expect(writes.entries == [])
        }
    }

    /// 驗證讀取探針比較兩邊讀出的內容，開團的順序不同也算不同
    ///
    /// - Parameter comparison: 共用資料庫讀出的內容與預期的結果
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: [
        ReadComparison(
            testDescription: "內容與順序都相同",
            campaignIDs: ["C2", "C1"],
            reminderSeconds: 100,
            expectedFieldNames: [[], []]
        ),
        ReadComparison(
            testDescription: "開團的順序不同",
            campaignIDs: ["C1", "C2"],
            reminderSeconds: 100,
            expectedFieldNames: [["id"], []]
        ),
        ReadComparison(
            testDescription: "提醒時間不同",
            campaignIDs: ["C2", "C1"],
            reminderSeconds: 200,
            expectedFieldNames: [[], ["reminderTimestamp"]]
        ),
    ])
    func readProbes_兩邊讀出的內容_回報是否相同(comparison: ReadComparison) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, _ in
            // Given
            let mirror = CampaignMirror(
                pair: MirroredPair(
                    legacy: makeReadingService(campaignIDs: ["C2", "C1"], reminderSeconds: 100),
                    shared: makeReadingService(
                        campaignIDs: comparison.campaignIDs,
                        reminderSeconds: comparison.reminderSeconds
                    ),
                    mirroring: mirroring
                )
            )

            // When
            var outcomes: [MirroredWriteOutcome] = []
            for probe in mirror.readProbes {
                let compareSecondary = try await probe.readPrimary()
                outcomes.append(await compareSecondary())
            }

            // Then
            #expect(
                mirror.readProbes.map(\.operationName) == ["fetchCampaigns", "fetchReminderLinks"]
            )
            #expect(outcomes == comparison.expectedOutcomes)
        }
    }
}

// MARK: - Nested Types

extension CampaignMirrorTests {

    /// `CampaignService` 的寫入，原始值是寫進問題紀錄的操作名稱
    enum WriteOperation: String, CaseIterable, Sendable {

        /// 新增或更新開團
        case saveCampaign

        /// 刪除開團
        case removeCampaign

        /// 開團改名
        case renameCampaign

        /// 新增或更新提醒
        case saveReminderLink

        /// 刪除提醒
        case removeReminderLink
    }

    /// 一組共用資料庫讀出的內容；SwiftData 固定讀出 `C2`、`C1` 與第 100 秒的提醒
    struct ReadComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 依順序的開團編號
        let campaignIDs: [String]

        /// 提醒時間，1970 年起的秒數
        let reminderSeconds: TimeInterval

        /// 每個探針預期不同的欄位，沒有不同時是空的
        let expectedFieldNames: [[String]]
    }
}

private extension CampaignMirrorTests.WriteOperation {

    /// 執行後預期記下的事件
    var event: String {
        switch self {
        case .saveCampaign:
            return "saveCampaign(C1,四月團)"

        case .removeCampaign:
            return "removeCampaign(C1,四月團)"

        case .renameCampaign:
            return "renameCampaign(C1,五月團,四月團)"

        case .saveReminderLink:
            return "saveReminderLink(C1,E1,100.0)"

        case .removeReminderLink:
            return "removeReminderLink(C1)"
        }
    }

    /// 執行這個寫入
    ///
    /// - Parameter service: 要呼叫的開團 Service
    /// - Throws: Service 丟出的錯誤
    func perform(with service: CampaignService) async throws(PersistenceError) {
        switch self {
        case .saveCampaign:
            try await service.saveCampaign(Campaign.fixture(id: "C1", name: "四月團"))

        case .removeCampaign:
            _ = try await service.removeCampaign("C1", "四月團")

        case .renameCampaign:
            try await service.renameCampaign(Campaign.fixture(id: "C1", name: "五月團"), "四月團")

        case .saveReminderLink:
            try await service.saveReminderLink(
                "C1",
                CampaignReminderLink(
                    eventIdentifier: "E1",
                    reminderTimestamp: Date(timeIntervalSince1970: 100)
                )
            )

        case .removeReminderLink:
            try await service.removeReminderLink("C1")
        }
    }
}

private extension CampaignMirrorTests.ReadComparison {

    /// 每個探針預期的比較結果
    var expectedOutcomes: [MirroredWriteOutcome] {
        expectedFieldNames.map { fieldNames in
            guard !fieldNames.isEmpty else {
                return .same
            }
            return .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "succeeded",
                    fieldNames: fieldNames
                )
            )
        }
    }
}

// MARK: - Private Method

private extension CampaignMirrorTests {

    /// 建立只記下呼叫內容的開團 Service，刪除開團時交回 `E1`
    ///
    /// - Parameters:
    ///   - name: 記在每個事件前面的名稱
    ///   - log: 記下呼叫的地方
    ///   - failure: 每次寫入都丟出的錯誤，`nil` 時成功
    /// - Returns: 開團 Service
    func makeService(
        _ name: String,
        log: EventLog,
        failure: SharedLedgerError? = nil
    ) -> CampaignService {
        let write: @Sendable (String) throws(PersistenceError) -> Void = { event in
            log.append("\(name) \(event)")
            if let failure {
                throw .saveFailed(underlying: failure)
            }
        }
        return CampaignService(
            fetchCampaigns: {
                log.append("\(name) fetchCampaigns")
                return []
            },
            saveCampaign: { campaign throws(PersistenceError) in
                try write("saveCampaign(\(campaign.id),\(campaign.name))")
            },
            removeCampaign: { id, campaignName throws(PersistenceError) in
                try write("removeCampaign(\(id),\(campaignName))")
                return "E1"
            },
            renameCampaign: { campaign, previousName throws(PersistenceError) in
                try write("renameCampaign(\(campaign.id),\(campaign.name),\(previousName))")
            },
            fetchReminderLinks: {
                log.append("\(name) fetchReminderLinks")
                return [:]
            },
            saveReminderLink: { campaignID, link throws(PersistenceError) in
                let seconds = link.reminderTimestamp.timeIntervalSince1970
                try write("saveReminderLink(\(campaignID),\(link.eventIdentifier),\(seconds))")
            },
            removeReminderLink: { campaignID throws(PersistenceError) in
                try write("removeReminderLink(\(campaignID))")
            }
        )
    }

    /// 建立讀出固定內容的開團 Service
    ///
    /// - Parameters:
    ///   - campaignIDs: 依順序的開團編號
    ///   - reminderSeconds: `C1` 與 `C2` 的提醒時間，1970 年起的秒數
    /// - Returns: 開團 Service
    func makeReadingService(
        campaignIDs: [String],
        reminderSeconds: TimeInterval
    ) -> CampaignService {
        var service = makeService("讀取", log: EventLog())
        service.fetchCampaigns = {
            campaignIDs.map { Campaign.fixture(id: $0, name: "團") }
        }
        service.fetchReminderLinks = {
            let link = CampaignReminderLink(
                eventIdentifier: "E1",
                reminderTimestamp: Date(timeIntervalSince1970: reminderSeconds)
            )
            return ["C1": link, "C2": link]
        }
        return service
    }
}
