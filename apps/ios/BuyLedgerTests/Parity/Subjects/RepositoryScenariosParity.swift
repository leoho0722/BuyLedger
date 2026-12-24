//
//  RepositoryScenariosParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 訂單、開團與主檔的讀寫：每個操作的回傳內容，以及全部完成後的帳本
///
/// - Note: 名稱不可只差 Unicode 寫法，也不可有重複的提醒或同一批重複的訂單編號：現行實作的結果取決於資料庫內的順序
struct RepositoryScenariosParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "repository-scenarios"
}

// MARK: - ParitySubjectProtocol

extension RepositoryScenariosParity: ParitySubjectProtocol {

    /// 每個操作的成功案例，以及每一種失敗與沒有寫入的情況
    var cases: [ParityCase<RepositoryScenario>] {
        OrderScenarios().cases + CampaignScenarios().cases + LookupNameScenarios().cases
            + PaymentMethodScenarios().cases + FeeItemScenarios().cases
            + OrderSourceScenarios().cases
    }

    /// 在記憶體資料庫依序執行操作
    ///
    /// - Parameter input: 初始帳本與操作
    /// - Returns: 每個操作的回傳內容與最後的帳本
    /// - Throws: 資料庫無法讀寫時拋出錯誤
    func evaluate(
        _ input: RepositoryScenario
    ) async throws(ParityFixtureError) -> RepositoryScenarioOutcome {
        do {
            let container = try input.dataset.makeContainer()
            let runner = RepositoryScenarioRunner(container: container)
            var results: [RepositoryResult] = []
            for operation in input.operations {
                results.append(try await runner.run(operation))
            }
            let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: container)
            return RepositoryScenarioOutcome(
                results: results,
                snapshot: LedgerDatasetChecksum(snapshot: snapshot).lines().map(\.text)
            )
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
    }
}
