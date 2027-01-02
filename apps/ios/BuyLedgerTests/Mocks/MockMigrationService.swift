//
//  MockMigrationService.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

@testable import BuyLedger

/// 由測試決定關卡與模式的遷移操作，並記下收到的工作
///
/// 串流的規則和正式的引擎相同：先送出目前的值，之後每次改變送出一次，主內容可以出現時關卡的串流結束
final class MockMigrationService: Sendable {

    // MARK: - Properties

    /// 每收到一件工作送出一次；走訪過的不會再出現，同時只能有一個走訪
    let arrivals: AsyncStream<MigrationRequest>

    /// 送出收到的工作
    private let arrivalContinuation: AsyncStream<MigrationRequest>.Continuation

    /// 由鎖保護的狀態
    private let lockedState: Mutex<State>

    /// 等引擎做完的方式
    private let waitUntilIdle: MigrationService.WaitUntilIdle

    // MARK: - Init

    /// 建立指定狀態的遷移操作
    ///
    /// - Parameters:
    ///   - status: 一開始的狀態
    ///   - waitUntilIdle: 等引擎做完的方式，預設立刻返回
    init(
        status: MigrationStatus = MigrationStatus(),
        waitUntilIdle: @escaping MigrationService.WaitUntilIdle = {}
    ) {
        (arrivals, arrivalContinuation) = AsyncStream.makeStream(of: MigrationRequest.self)
        lockedState = Mutex(State(status: status))
        self.waitUntilIdle = waitUntilIdle
    }
}

// MARK: - Nested Types

private extension MockMigrationService {

    /// 由鎖保護的狀態
    struct State {

        /// 引擎目前的狀態
        var status: MigrationStatus

        /// 收到的工作
        var requests: [MigrationRequest] = []

        /// 要求準備的次數
        var preparationCount = 0

        /// 還在接收關卡的串流
        var gateContinuations: [AsyncStream<MigrationStatus.LaunchGate>.Continuation] = []

        /// 還在接收狀態的串流
        var statusContinuations: [AsyncStream<MigrationStatus>.Continuation] = []
    }
}

// MARK: - Computed Properties

extension MockMigrationService {

    /// 交給受測程式的操作
    var service: MigrationService {
        MigrationService(
            prepare: { self.prepare() },
            send: { self.receive($0) },
            statuses: { self.statuses() },
            waitUntilIdle: waitUntilIdle
        )
    }

    /// 到目前為止依序收到的工作
    var requests: [MigrationRequest] {
        lockedState.withLock { $0.requests }
    }

    /// 要求準備的次數
    var preparationCount: Int {
        lockedState.withLock { $0.preparationCount }
    }
}

// MARK: - Internal Method

extension MockMigrationService {

    /// 換成新的狀態，送給所有還在接收的串流
    ///
    /// - Parameters:
    ///   - gate: 新的關卡
    ///   - mode: 新的模式，`nil` 時不改變
    ///   - legacyData: SwiftData 的資料有沒有匯入，`nil` 時不改變
    func update(
        gate: MigrationStatus.LaunchGate,
        mode: MigrationMode? = nil,
        legacyData: LegacyDataState? = nil
    ) {
        lockedState.withLock { state in
            let hasChangedGate = gate != state.status.gate
            state.status.gate = gate
            if let mode {
                state.status.mode = mode
            }
            if let legacyData {
                state.status.legacyData = legacyData
            }
            for continuation in state.statusContinuations {
                continuation.yield(state.status)
            }
            guard hasChangedGate else {
                return
            }

            for continuation in state.gateContinuations {
                continuation.yield(gate)
                if gate == .ready {
                    continuation.finish()
                }
            }
        }
    }
}

// MARK: - Private Method

private extension MockMigrationService {

    /// 開始準備，先送出目前的關卡
    ///
    /// - Returns: 關卡的串流
    func prepare() -> AsyncStream<MigrationStatus.LaunchGate> {
        let (stream, continuation) = AsyncStream.makeStream(of: MigrationStatus.LaunchGate.self)
        lockedState.withLock { state in
            state.preparationCount += 1
            continuation.yield(state.status.gate)
            guard state.status.gate != .ready else {
                continuation.finish()
                return
            }
            state.gateContinuations.append(continuation)
        }
        return stream
    }

    /// 訂閱狀態，先送出目前的狀態
    ///
    /// - Returns: 狀態的串流
    func statuses() -> AsyncStream<MigrationStatus> {
        let (stream, continuation) = AsyncStream.makeStream(of: MigrationStatus.self)
        lockedState.withLock { state in
            continuation.yield(state.status)
            state.statusContinuations.append(continuation)
        }
        return stream
    }

    /// 記下收到的工作
    ///
    /// - Parameter request: 收到的工作
    func receive(_ request: MigrationRequest) {
        lockedState.withLock { $0.requests.append(request) }
        arrivalContinuation.yield(request)
    }
}
