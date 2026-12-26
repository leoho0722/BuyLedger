//
//  LaunchDecisionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `LaunchDecision` 的單元測試，每一列狀況對照一個結果
struct LaunchDecisionTests {

    // MARK: - Tests

    /// 驗證每一種狀況的下一步
    ///
    /// - Parameter situation: 啟動時的狀況與預期的結果
    @Test(arguments: LaunchSituation.situations)
    func next_每一種狀況_回傳對應的下一步(situation: LaunchSituation) {
        // When
        let decision = LaunchDecision.next(for: situation.facts)

        // Then
        #expect(decision == situation.decision)
    }

    // spectra-scenario: shadow-dual-write / A repair that keeps failing
    /// 驗證每一步都做不成時，任何開始的狀況都在有限的步驟內結束，而且沒有一步做兩次
    ///
    /// - Parameter situation: 啟動時的狀況
    @Test(arguments: LaunchSituation.situations)
    func next_每一步都做不成_每一步最多做一次就有結果(situation: LaunchSituation) {
        // Given
        var facts = situation.facts
        facts.attemptedSteps = []
        facts.legacyOrders = .notCounted
        var performedSteps: [LaunchStep] = []

        // When
        while case .perform(let step) = LaunchDecision.next(for: facts),
              performedSteps.count <= LaunchStep.allCases.count {
            performedSteps.append(step)
            facts.attemptedSteps.insert(step)
            switch step {
            case .openLedger:
                facts.ledgerAccess = .unopenable

            case .checkLedger:
                facts.isLedgerIntact = false

            case .countLegacyOrders:
                facts.legacyOrders = .unreadable

            default:
                break
            }
        }

        // Then
        #expect(performedSteps.count == Set(performedSteps).count)
        if case .established(let state) = facts.stateAccess, state.primaryStore == .swiftData {
            let decision = LaunchDecision.next(for: facts)
            switch facts.buildPrimaryStore {
            case .swiftData:
                #expect(decision == .enter(.swiftData))

            case .shared:
                #expect(isBlockingDecision(decision))
            }
        }
    }

    /// 驗證以共用資料庫為主的版本停在阻擋畫面的每一種出口：原因、可以選的動作，以及使用者重試時的下一步
    ///
    /// - Parameter exit: 一種出口
    @Test("每一種出口的原因、動作與重試的下一步", arguments: LaunchSituation.exits)
    func next_以共用資料庫為主的出口_阻擋後重試有下一步(exit: LaunchSituation.Exit) {
        // When
        let decision = LaunchDecision.next(for: exit.facts)
        let retryDecision = LaunchDecision.next(for: exit.retryFacts)

        // Then
        #expect(decision == exit.decision)
        #expect(retryDecision == exit.retryDecision)
        if case .block(let reason) = decision {
            #expect(reason.resolutions == exit.resolutions)
        }
    }

    /// 驗證以共用資料庫為主的版本，任何狀況都不以 SwiftData 進入主內容
    @Test("以共用資料庫為主的版本永遠不以 SwiftData 進入主內容")
    func next_共用資料庫版本的任何狀況_不以SwiftData進入() {
        // Given
        let bases = LaunchSituation.situations.map(\.facts)

        // When
        let offendingFacts = bases.flatMap { base in
            sharedBuildVariants(of: base).filter {
                LaunchDecision.next(for: $0) == .enter(.swiftData)
            }
        }

        // Then
        #expect(offendingFacts.isEmpty)
    }

    /// 驗證除了狀態檔較新以外，每一種阻擋原因都有動作可以選
    ///
    /// - Parameter reason: 阻擋的原因
    @Test(arguments: LaunchBlockReason.testCases)
    func resolutions_每一種阻擋原因_只有狀態檔較新時沒有動作(reason: LaunchBlockReason) {
        // Then
        #expect(reason.resolutions.isEmpty == (reason == .newerState))
    }

    /// 驗證落地第一次沒有完成時只能重試，兩次之後才可以用現有的資料繼續
    ///
    /// - Parameters:
    ///   - attemptCount: 已經試過的次數
    ///   - resolutions: 預期可以選的動作
    @Test(
        arguments: [
            (1, [LaunchResolution.retry]),
            (2, [.retry, .continueWithLegacyStore]),
            (3, [.retry, .continueWithLegacyStore]),
            (nil, [.retry, .continueWithLegacyStore]),
        ] as [(Int?, [LaunchResolution])]
    )
    func resolutions_落地沒有完成_試過兩次才可以用現有的資料繼續(
        attemptCount: Int?,
        resolutions: [LaunchResolution]
    ) {
        // When
        let reason = LaunchBlockReason.landingFailed(.notEqual, attemptCount: attemptCount)

        // Then
        #expect(reason.resolutions == resolutions)
    }
}

// MARK: - Private Method

private extension LaunchDecisionTests {

    /// 結果是否讓主內容出現不了：阻擋畫面，或先復原 SwiftData
    ///
    /// - Parameter decision: 啟動判斷的結果
    /// - Returns: 是否擋住主內容
    func isBlockingDecision(_ decision: LaunchDecision) -> Bool {
        switch decision {
        case .block, .requireLegacyStoreRecovery:
            true

        case .perform, .enter:
            false
        }
    }

    /// 由一種狀況展開以共用資料庫為主的版本的各種組合
    ///
    /// - Parameter base: 原本的狀況
    /// - Returns: 各項條件的所有組合
    func sharedBuildVariants(of base: LaunchFacts) -> [LaunchFacts] {
        var shared = base
        shared.buildPrimaryStore = .shared
        let steps: [Set<LaunchStep>] = [[], Set(LaunchStep.allCases)]
            + LaunchStep.allCases.map { [$0] }
        let legacyOrders: [LaunchFacts.LegacyOrderCount] = [
            .notCounted, .unreadable, .counted(0), .counted(3),
        ]

        var variants = expanding([shared], \.isLegacyStoreAvailable, with: [true, false])
        variants = expanding(variants, \.isLedgerSuspended, with: [true, false])
        variants = expanding(variants, \.canMoveAsideAutomatically, with: [true, false])
        variants = expanding(variants, \.isLedgerIntact, with: [nil, true, false])
        variants = expanding(variants, \.legacyOrders, with: legacyOrders)
        variants = expanding(variants, \.attemptedSteps, with: steps)
        return expanding(variants, \.isRetrying, with: [true, false])
    }

    /// 讓每一個狀況的一項條件換成每一個值
    ///
    /// - Parameters:
    ///   - facts: 目前的組合
    ///   - keyPath: 要替換的條件
    ///   - values: 這項條件的值
    /// - Returns: 展開之後的組合
    func expanding<Value>(
        _ facts: [LaunchFacts],
        _ keyPath: WritableKeyPath<LaunchFacts, Value>,
        with values: [Value]
    ) -> [LaunchFacts] {
        facts.flatMap { base in
            values.map { value in
                var variant = base
                variant[keyPath: keyPath] = value
                return variant
            }
        }
    }
}
