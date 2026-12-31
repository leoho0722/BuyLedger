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

            case .openLegacyStore:
                facts.legacyStore = .unopenable

            case .checkLedger:
                facts.ledgerIntegrity = .damaged

            case .countLegacyOrders:
                facts.legacyOrders = .unreadable

            default:
                break
            }
        }

        // Then
        #expect(performedSteps.count == Set(performedSteps).count)
        if case .established(let state) = facts.stateAccess, state.primaryStore == .swiftData {
            #expect(isBlockingDecision(LaunchDecision.next(for: facts)))
        }
    }

    /// 驗證停在阻擋畫面的每一種出口：原因、可以選的動作，以及使用者重試時的下一步
    ///
    /// - Parameter exit: 一種出口
    @Test("每一種出口的原因、動作與重試的下一步", arguments: LaunchSituation.exits)
    func next_每一種出口_阻擋後重試有下一步(exit: LaunchSituation.Exit) {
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

    /// 驗證任何狀況都要已經切換，共用資料庫也開啟並通過檢查，裝置上的 SwiftData 又已經退役，才進入主內容
    @Test("已經切換、檢查過也不再需要 SwiftData 才進入主內容")
    func next_任何狀況_共用資料庫可以使用而且SwiftData已經退役才進入主內容() {
        // Given
        let bases = LaunchSituation.situations.map(\.facts)

        // When
        let enteringFacts = bases.flatMap { base in
            makeVariants(of: base).filter { LaunchDecision.next(for: $0) == .enter }
        }

        // Then
        #expect(!enteringFacts.isEmpty)
        #expect(enteringFacts.allSatisfy(isLedgerUsable(_:)))
        #expect(enteringFacts.allSatisfy(isLegacyStoreRetiredOrUnrelated(_:)))
    }

    /// 驗證已經切換或 SwiftData 已經退役時，任何狀況都不會自動開啟或匯入 SwiftData
    @Test("切換或退役之後不開啟 SwiftData")
    func next_已經切換或退役_不開啟也不匯入SwiftData() {
        // Given
        let bases = LaunchSituation.situations.map(\.facts).filter(isLegacyStoreUnneeded(_:))
        let legacySteps: [LaunchStep] = [.openLegacyStore, .countLegacyOrders, .switchPrimary]

        // When
        let decisions = bases.flatMap { base in
            makeVariants(of: base).map { LaunchDecision.next(for: $0) }
        }

        // Then
        #expect(!decisions.isEmpty)
        #expect(legacySteps.allSatisfy { !decisions.contains(.perform($0)) })
        #expect(!decisions.contains(.requireLegacyStoreRecovery))
    }

    /// 驗證除了狀態檔較新以外，每一種阻擋原因都有動作可以選
    ///
    /// - Parameter reason: 阻擋的原因
    @Test(arguments: LaunchBlockReason.testCases)
    func resolutions_每一種阻擋原因_只有狀態檔較新時沒有動作(reason: LaunchBlockReason) {
        // Then
        #expect(reason.resolutions.isEmpty == (reason == .newerState))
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

    /// 狀態檔是否以共用資料庫為主，而且共用資料庫已經開啟、檔案通過檢查，也有完成標記
    ///
    /// - Parameter facts: 啟動時看到的狀況
    /// - Returns: 可以用來顯示主內容時為 `true`
    func isLedgerUsable(_ facts: LaunchFacts) -> Bool {
        guard case .established(let state) = facts.stateAccess,
              case .readable(let status) = facts.ledgerAccess else {
            return false
        }
        return state.primaryStore == .shared && facts.ledgerIntegrity == .intact && status.isFilled
    }

    /// 裝置上的 SwiftData 是否已經退役，不會再自動匯入
    ///
    /// - Parameter facts: 啟動時看到的狀況
    /// - Returns: 退役的紀錄不用重寫、沒有 SwiftData 的檔案，或帳本從空白開始而和它沒有相同過時為 `true`
    func isLegacyStoreRetiredOrUnrelated(_ facts: LaunchFacts) -> Bool {
        guard case .established(let state) = facts.stateAccess,
              facts.legacyStore != .missing,
              let lastMatchedAt = facts.ledgerAccess.status?.lastMatchedAt else {
            return true
        }
        return !state.isRetirementNeeded(lastMatchedAt: lastMatchedAt)
    }

    /// 狀態檔是否已經確定不再需要 SwiftData
    ///
    /// - Parameter facts: 啟動時看到的狀況
    /// - Returns: 以共用資料庫為主，或 SwiftData 已經退役時為 `true`
    func isLegacyStoreUnneeded(_ facts: LaunchFacts) -> Bool {
        guard case .established(let state) = facts.stateAccess else {
            return false
        }
        return state.primaryStore == .shared || state.isLegacyStoreRetired
    }

    /// 由一種狀況展開各種組合
    ///
    /// - Parameter base: 原本的狀況
    /// - Returns: 各項條件的所有組合
    func makeVariants(of base: LaunchFacts) -> [LaunchFacts] {
        let steps: [Set<LaunchStep>] = [[], Set(LaunchStep.allCases)]
            + LaunchStep.allCases.map { [$0] }
        let legacyOrders: [LaunchFacts.LegacyOrderCount] = [
            .notCounted, .unreadable, .counted(0), .counted(3),
        ]

        let legacyStores: [LegacyStoreAccess] = [.missing, .notOpened, .opened, .unopenable]
        var variants = expanding([base], \.legacyStore, with: legacyStores)
        variants = expanding(variants, \.isLedgerSuspended, with: [true, false])
        variants = expanding(variants, \.canMoveAsideAutomatically, with: [true, false])
        variants = expanding(variants, \.ledgerIntegrity, with: [.unchecked, .intact, .damaged])
        variants = expanding(variants, \.legacyOrders, with: legacyOrders)
        variants = expanding(variants, \.attemptedSteps, with: steps)
        return expanding(
            variants,
            \.allowances,
            with: [LaunchAllowances.none, LaunchResolution.retry.allowances]
        )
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
