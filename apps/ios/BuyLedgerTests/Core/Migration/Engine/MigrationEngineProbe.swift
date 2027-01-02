//
//  MigrationEngineProbe.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 記錄遷移引擎執行過的工作，並讓工作停住直到測試放行
actor MigrationEngineProbe {

    // MARK: - Properties

    /// 每件工作開始執行時送出一次
    nonisolated let starts: AsyncStream<MigrationRequest>

    /// 送出開始執行的工作
    private let startContinuation: AsyncStream<MigrationRequest>.Continuation

    /// 依開始順序記錄的工作
    private(set) var performedRequests: [MigrationRequest] = []

    /// 同一時間執行中工作數的最大值
    private(set) var maximumRunningCount = 0

    /// 目前執行中的工作數
    private var runningCount = 0

    /// 是否已經放行
    private var isReleased = false

    /// 停住中的工作
    private var waiters: [CheckedContinuation<Void, Never>] = []

    // MARK: - Init

    /// 建立尚未放行的記錄器
    init() {
        (starts, startContinuation) = AsyncStream.makeStream(of: MigrationRequest.self)
    }
}

// MARK: - Internal Method

extension MigrationEngineProbe {

    /// 建立由這個記錄器執行工作的引擎
    ///
    /// - Parameters:
    ///   - intermediateMode: 每件工作開始時更新的模式，`nil` 時不更新
    ///   - finalMode: 每件工作結束時更新的模式，`nil` 時不更新
    ///   - opensGateEarly: 是否在工作停住之前就讓主內容出現；`false` 時不改變
    /// - Returns: 新的引擎
    nonisolated func makeEngine(
        reporting intermediateMode: MigrationMode? = nil,
        finalMode: MigrationMode? = nil,
        opensGateEarly: Bool = false
    ) -> MigrationEngine {
        MigrationEngine { request, update in
            if opensGateEarly {
                update { $0.gate = .ready }
            }
            if let intermediateMode {
                update { $0.mode = intermediateMode }
            }
            await self.perform(request)
            if let finalMode {
                update { $0.mode = finalMode }
            }
        }
    }

    /// 記錄一件工作，放行前停在這裡
    ///
    /// - Parameter request: 執行中的工作
    func perform(_ request: MigrationRequest) async {
        performedRequests.append(request)
        runningCount += 1
        maximumRunningCount = max(maximumRunningCount, runningCount)
        startContinuation.yield(request)
        if !isReleased {
            await withCheckedContinuation { waiters.append($0) }
        }
        runningCount -= 1
    }

    /// 放行停住的工作，之後的工作不再停住
    func releaseRequests() {
        isReleased = true
        for waiter in waiters {
            waiter.resume()
        }
        waiters = []
    }
}
