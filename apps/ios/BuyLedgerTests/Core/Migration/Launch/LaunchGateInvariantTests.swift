//
//  LaunchGateInvariantTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import ComposableArchitecture
import Testing

@testable import BuyLedger

/// 主內容可以出現之後，任何遷移工作都不能把它收回的單元測試，使用真正的引擎與兩個資料庫
struct LaunchGateInvariantTests {

    // MARK: - Tests

    // spectra-scenario: shared-presentation-store / Migration requests after the launch
    /// 驗證關卡變成 `ready` 之後送出每一種工作，關卡都不改變
    ///
    /// - Parameter buildPrimaryStore: 這個版本要以哪一個資料庫為主
    /// - Throws: 建立裝置、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test(
        "主內容出現後送出任何工作，關卡都不改變",
        .timeLimit(.minutes(1)),
        arguments: [MigrationPrimaryStore.swiftData, .shared]
    )
    func send_關卡已經開啟_任何工作都不改變關卡(buildPrimaryStore: MigrationPrimaryStore) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let operations = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: buildPrimaryStore
        )
        .makeOperations()
        let gates = LockIsolated<[MigrationStatus.LaunchGate]>([])
        let engine = makeEngine(performing: operations, recordingGatesTo: gates)
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()
        let gateAfterLaunch = engine.status.gate
        let updateCountAfterLaunch = gates.value.count
        // 讓之後的比對與重新檢查有差異要處理
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        let requests = makeEveryRequest()

        // When
        for request in requests {
            engine.send(request)
            await engine.waitUntilIdle()
        }

        // Then
        #expect(gateAfterLaunch == .ready)
        #expect(gates.value.count > updateCountAfterLaunch)
        #expect(gates.value.dropFirst(updateCountAfterLaunch).allSatisfy { $0 == .ready })
        #expect(engine.status.gate == .ready)
        #expect(Set(requests.map(makeKind(of:))) == Set(Kind.allCases))
        try await operations.ledger.environment.object.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension LaunchGateInvariantTests {

    /// 建立和正式程式相同的引擎，另外記下每次更新後的關卡
    ///
    /// - Parameters:
    ///   - operations: 執行工作的操作
    ///   - gates: 記下關卡的地方
    /// - Returns: 遷移引擎
    func makeEngine(
        performing operations: MigrationOperations,
        recordingGatesTo gates: LockIsolated<[MigrationStatus.LaunchGate]>
    ) -> MigrationEngine {
        MigrationEngine(initialGate: operations.launch.initialGate) { request, update in
            await operations.perform(request) { change in
                // 兩個閉包都不能逃逸，語言不允許直接把一個交給另一個
                withoutActuallyEscaping(change) { change in
                    update { status in
                        change(&status)
                        let gate = status.gate
                        gates.withValue { $0.append(gate) }
                    }
                }
            }
        }
    }

    /// 每一種工作各一件，阻擋畫面的每一個動作都送
    ///
    /// - Returns: 依送出順序排列的工作
    func makeEveryRequest() -> [MigrationRequest] {
        let resolutions = LaunchResolution.allCases.map {
            MigrationRequest.resolveBlock($0, reason: .switchAborted(.switchAborted))
        }
        return resolutions + [
            .recheck,
            .compareStores,
            .prepareLedger,
            .compareStoresDaily,
            .importLegacyStore,
            .checkFormulas,
            .refreshReport,
        ]
    }

    /// 工作的種類；新增工作時這裡編譯不過，要一併加進要送出的清單
    ///
    /// - Parameter request: 工作
    /// - Returns: 工作的種類
    func makeKind(of request: MigrationRequest) -> Kind {
        switch request {
        case .prepareLedger:
            .prepareLedger

        case .resolveBlock:
            .resolveBlock

        case .importLegacyStore:
            .importLegacyStore

        case .compareStoresDaily:
            .compareStoresDaily

        case .compareStores:
            .compareStores

        case .checkFormulas:
            .checkFormulas

        case .recheck:
            .recheck

        case .refreshReport:
            .refreshReport
        }
    }
}

// MARK: - Nested Types

private extension LaunchGateInvariantTests {

    /// `MigrationRequest` 的種類，不含附帶的內容
    enum Kind: CaseIterable {

        /// 啟動時的準備
        case prepareLedger

        /// 阻擋畫面的動作
        case resolveBlock

        /// 匯入
        case importLegacyStore

        /// 每天一次的比對
        case compareStoresDaily

        /// 立刻比對
        case compareStores

        /// 對照公式
        case checkFormulas

        /// 重新檢查
        case recheck

        /// 讀出狀態頁的內容
        case refreshReport
    }
}
