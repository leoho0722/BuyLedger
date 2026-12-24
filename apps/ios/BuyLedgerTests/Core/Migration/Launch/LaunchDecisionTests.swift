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
            #expect(LaunchDecision.next(for: facts) == .enter(.swiftData))
        }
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
