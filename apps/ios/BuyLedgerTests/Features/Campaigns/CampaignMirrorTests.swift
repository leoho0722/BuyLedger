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
        var service = CampaignService.testValue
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
