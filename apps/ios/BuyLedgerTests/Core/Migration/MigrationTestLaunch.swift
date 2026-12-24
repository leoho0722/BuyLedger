//
//  MigrationTestLaunch.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 在測試裝置上的一次啟動，直接執行遷移工作並記下每次更新後的狀態
struct MigrationTestLaunch: Sendable {

    // MARK: - Properties

    /// 遷移的操作
    let operations: MigrationOperations

    /// 主內容出現之前的準備結束時的模式
    let preparedMode: MigrationMode

    /// 到目前為止每次更新後的狀態
    private let recordedStatuses: LockIsolated<[MigrationStatus]>

    // MARK: - Init

    /// 啟動並做完主內容出現之前的準備
    ///
    /// - Parameter operations: 這次啟動的遷移操作
    init(_ operations: MigrationOperations) async {
        let recordedStatuses = LockIsolated([MigrationStatus()])
        self.operations = operations
        self.recordedStatuses = recordedStatuses
        await operations.perform(
            .prepareLedger,
            update: Self.makeUpdate(recordingTo: recordedStatuses)
        )
        preparedMode = recordedStatuses.value.last?.mode ?? .notImported
    }
}

// MARK: - Computed Properties

extension MigrationTestLaunch {

    /// 目前的狀態
    var status: MigrationStatus {
        recordedStatuses.value.last ?? MigrationStatus()
    }

    /// 到目前為止每次更新後的狀態，第一個是更新之前的
    var statuses: [MigrationStatus] {
        recordedStatuses.value
    }

    /// 在兩個資料庫執行寫入的方式，結果記在共用資料庫
    var mirroring: LedgerMirroring {
        LedgerMirroring(
            coordinator: operations.coordinator,
            environment: operations.ledger.environment,
            recordWrite: { [ledger = operations.ledger] operationName, outcome in
                await ledger.recordWrite(operationName, outcome)
            },
            requestPhotoRepair: { _ in }
        )
    }

    /// 模式的每次改變，相同的模式只留第一次
    var modes: [MigrationMode] {
        changes(of: \.mode)
    }

    /// 關卡的每次改變，相同的關卡只留第一次
    var gates: [MigrationStatus.LaunchGate] {
        changes(of: \.gate)
    }

    /// 目前阻擋主內容的原因，沒有阻擋時為 `nil`
    var blockReason: LaunchBlockReason? {
        guard case .blocked(let block) = status.gate else {
            return nil
        }
        return block.reason
    }
}

// MARK: - Internal Method

extension MigrationTestLaunch {

    /// 執行一件工作
    ///
    /// - Parameter request: 要執行的工作
    /// - Returns: 結束後的模式
    func perform(_ request: MigrationRequest) async -> MigrationMode {
        await operations.perform(request, update: Self.makeUpdate(recordingTo: recordedStatuses))
        return status.mode
    }

    /// 建立在兩個資料庫執行寫入的訂單操作，結果記在共用資料庫
    ///
    /// - Parameter database: SwiftData 的資料庫，可以換成會失敗的
    /// - Returns: 訂單操作
    func makeOrderService(for database: any BuyLedgerDatabaseProtocol) -> OrderService {
        OrderMirror(database: database, mirroring: mirroring, makeUUID: { UUID() }).service
    }

    /// 讀出共用資料庫的遷移狀態
    ///
    /// - Returns: 遷移狀態
    /// - Throws: 讀不出來時由 `#require` 丟出
    func sharedStatus() async throws -> SharedLedgerStatus {
        try #require(await operations.ledger.status())
    }

    /// 讀過每張照片的內容後計算共用資料庫的 checksum
    ///
    /// - Returns: checksum，有照片遺失或毀損時為 `nil`
    /// - Throws: 讀取失敗時丟出錯誤
    func sharedChecksum() async throws -> String? {
        let environment = operations.ledger.environment
        return try await AlignmentTestSupport.sharedChecksum(
            of: AlignmentTestSupport.takeSnapshot(of: environment),
            in: environment
        )
    }

    /// 結束這次啟動，關閉共用資料庫的連線
    ///
    /// - Throws: 所在的工作被取消時丟出錯誤
    func terminate() async throws {
        try await operations.ledger.environment.object.close()
    }
}

// MARK: - Private Method

private extension MigrationTestLaunch {

    /// 取出狀態裡一個內容的每次改變
    ///
    /// - Parameter keyPath: 要看的內容
    /// - Returns: 依序排列，連續相同的只留第一次
    func changes<Value: Equatable>(of keyPath: KeyPath<MigrationStatus, Value>) -> [Value] {
        statuses.map { $0[keyPath: keyPath] }.reduce(into: []) { values, value in
            if values.last != value {
                values.append(value)
            }
        }
    }

    /// 建立把更新後的狀態接在後面的更新方式；工作一次只執行一件，不會有兩個更新同時進行
    ///
    /// - Parameter recordedStatuses: 到目前為止每次更新後的狀態
    /// - Returns: 更新狀態的方式
    static func makeUpdate(
        recordingTo recordedStatuses: LockIsolated<[MigrationStatus]>
    ) -> MigrationEngine.Update {
        { change in
            var status = recordedStatuses.value.last ?? MigrationStatus()
            change(&status)
            recordedStatuses.withValue { [status] in
                $0.append(status)
            }
        }
    }
}
