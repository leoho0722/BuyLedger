//
//  LaunchDeciderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `LaunchDecider` 的單元測試，每一列狀況對照一個結果
struct LaunchDeciderTests {

    // MARK: - Tests

    /// 驗證每一種狀況的下一步
    ///
    /// - Parameter situation: 啟動時的狀況與預期的結果
    @Test(arguments: LaunchSituationCases().situations)
    func decide_每一種狀況_回傳對應的下一步(situation: LaunchSituation) {
        // When
        let decision = LaunchDecider(conditions: situation.conditions).decide()

        // Then
        #expect(decision == situation.decision)
    }

    /// 驗證每一步都做不成時，任何開始的狀況都在有限的步驟內結束，而且沒有一步做兩次
    ///
    /// - Parameter situation: 啟動時的狀況
    @Test(arguments: LaunchSituationCases().situations)
    func decide_每一步都做不成_每一步最多做一次就有結果(situation: LaunchSituation) {
        // Given
        var conditions = situation.conditions
        conditions.attemptedSteps = []
        conditions.legacyOrders = .notCounted
        var performedSteps: [LaunchStep] = []

        // When
        while case .perform(let step) = LaunchDecider(conditions: conditions).decide(),
              performedSteps.count <= LaunchStep.allCases.count {
            performedSteps.append(step)
            conditions.attemptedSteps.insert(step)
            switch step {
            case .openLedger:
                conditions.ledgerAccess = .unopenable

            case .openLegacyStore:
                conditions.legacyStore = .unopenable

            case .checkLedger:
                conditions.ledgerIntegrity = .damaged

            case .countLegacyOrders:
                conditions.legacyOrders = .unreadable

            default:
                break
            }
        }

        // Then
        #expect(performedSteps.count == Set(performedSteps).count)
        if case .established(let state) = conditions.stateAccess, state.primaryStore == .swiftData {
            #expect(isBlockingDecision(LaunchDecider(conditions: conditions).decide()))
        }
    }

    // spectra-scenario: primary-store-switch / The integrity check does not complete
    /// 驗證共用資料庫沒有檢查完時，任何狀況都不進入主內容、不切換，也不因此自動移開或寫成毀損
    @Test("沒有檢查完時不當成毀損，也不自動移開")
    func decide_沒有檢查完_停在阻擋畫面而且不移開() {
        // Given
        let conditions = LaunchSituationCases().situations.map(\.conditions)
            .filter { $0.ledgerIntegrity == .damaged }
            .map { base in
                var conditions = base
                conditions.ledgerIntegrity = .notCompleted
                return conditions
            }

        // When
        let decisions = conditions.map { LaunchDecider(conditions: $0).decide() }

        // Then
        #expect(!decisions.isEmpty)
        #expect(decisions.allSatisfy(isBlockingDecision(_:)))
        #expect(!decisions.contains(.block(.sharedUnavailable(.damaged))))
    }

    /// 驗證停在阻擋畫面的每一種出口：原因、可以選的動作，以及使用者重試時的下一步
    ///
    /// - Parameter exit: 一種出口
    @Test("每一種出口的原因、動作與重試的下一步", arguments: LaunchSituationCases().exits)
    func decide_每一種出口_阻擋後重試有下一步(exit: LaunchSituation.Exit) {
        // When
        let decision = LaunchDecider(conditions: exit.conditions).decide()
        let retryDecision = LaunchDecider(conditions: exit.retryConditions).decide()

        // Then
        #expect(decision == exit.decision)
        #expect(retryDecision == exit.retryDecision)
        if case .block(let reason) = decision {
            #expect(reason.resolutions == exit.resolutions)
        }
    }

    /// 驗證任何狀況都要已經切換，共用資料庫也開啟並通過檢查，裝置上的 SwiftData 又已經退役，才進入主內容
    @Test("已經切換、檢查過也不再需要 SwiftData 才進入主內容")
    func decide_任何狀況_共用資料庫可以使用而且SwiftData已經退役才進入主內容() {
        // Given
        let bases = LaunchSituationCases().situations.map(\.conditions)

        // When
        let enteringConditions = bases.flatMap { base in
            makeVariants(of: base).filter { LaunchDecider(conditions: $0).decide() == .enter }
        }

        // Then
        #expect(!enteringConditions.isEmpty)
        #expect(enteringConditions.allSatisfy(isLedgerUsable(_:)))
        #expect(enteringConditions.allSatisfy(isLegacyStoreRetiredOrUnrelated(_:)))
    }

    /// 驗證已經切換或 SwiftData 已經退役時，任何狀況都不會自動開啟或匯入 SwiftData
    @Test("切換或退役之後不開啟 SwiftData")
    func decide_已經切換或退役_不開啟也不匯入SwiftData() {
        // Given
        let bases = LaunchSituationCases().situations
            .map(\.conditions)
            .filter(isLegacyStoreUnneeded(_:))
        let legacySteps: [LaunchStep] = [.openLegacyStore, .countLegacyOrders, .switchPrimary]

        // When
        let decisions = bases.flatMap { base in
            makeVariants(of: base).map { LaunchDecider(conditions: $0).decide() }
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

private extension LaunchDeciderTests {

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
    /// - Parameter conditions: 啟動時看到的狀況
    /// - Returns: 可以用來顯示主內容時為 `true`
    func isLedgerUsable(_ conditions: LaunchConditions) -> Bool {
        guard case .established(let state) = conditions.stateAccess,
              case .readable(let status) = conditions.ledgerAccess else {
            return false
        }
        return state.primaryStore == .shared
            && conditions.ledgerIntegrity == .intact
            && status.isFilled
    }

    /// 裝置上的 SwiftData 是否已經退役，不會再自動匯入
    ///
    /// - Parameter conditions: 啟動時看到的狀況
    /// - Returns: 退役的紀錄不用重寫、沒有 SwiftData 的檔案，或帳本從空白開始而和它沒有相同過時為 `true`
    func isLegacyStoreRetiredOrUnrelated(_ conditions: LaunchConditions) -> Bool {
        guard case .established(let state) = conditions.stateAccess,
              conditions.legacyStore != .missing,
              let lastMatchedAt = conditions.ledgerAccess.status?.lastMatchedAt else {
            return true
        }
        return !state.isRetirementNeeded(lastMatchedAt: lastMatchedAt)
    }

    /// 狀態檔是否已經確定不再需要 SwiftData
    ///
    /// - Parameter conditions: 啟動時看到的狀況
    /// - Returns: 以共用資料庫為主，或 SwiftData 已經退役時為 `true`
    func isLegacyStoreUnneeded(_ conditions: LaunchConditions) -> Bool {
        guard case .established(let state) = conditions.stateAccess else {
            return false
        }
        return state.primaryStore == .shared || state.isLegacyStoreRetired
    }

    /// 由一種狀況展開各種組合
    ///
    /// - Parameter base: 原本的狀況
    /// - Returns: 各項條件的所有組合
    func makeVariants(of base: LaunchConditions) -> [LaunchConditions] {
        let steps: [Set<LaunchStep>] = [[], Set(LaunchStep.allCases)]
            + LaunchStep.allCases.map { [$0] }
        let legacyOrders: [LaunchConditions.LegacyOrderCount] = [
            .notCounted, .unreadable, .counted(0), .counted(3),
        ]

        let legacyStores: [LegacyStoreAccess] = [.missing, .notOpened, .opened, .unopenable]
        var variants = expanding([base], \.legacyStore, with: legacyStores)
        variants = expanding(variants, \.isLedgerSuspended, with: [true, false])
        variants = expanding(variants, \.canMoveAsideAutomatically, with: [true, false])
        let integrities: [LaunchConditions.LedgerIntegrity] = [
            .unchecked, .intact, .damaged, .notCompleted,
        ]
        variants = expanding(variants, \.ledgerIntegrity, with: integrities)
        variants = expanding(variants, \.legacyOrders, with: legacyOrders)
        variants = expanding(variants, \.attemptedSteps, with: steps)
        return expanding(
            variants,
            \.allowances,
            with: [LaunchAllowances(), LaunchResolution.retry.allowances]
        )
    }

    /// 讓每一個狀況的一項條件換成每一個值
    ///
    /// - Parameters:
    ///   - conditions: 目前的組合
    ///   - keyPath: 要替換的條件
    ///   - values: 這項條件的值
    /// - Returns: 展開之後的組合
    func expanding<Value>(
        _ conditions: [LaunchConditions],
        _ keyPath: WritableKeyPath<LaunchConditions, Value>,
        with values: [Value]
    ) -> [LaunchConditions] {
        conditions.flatMap { base in
            values.map { value in
                var variant = base
                variant[keyPath: keyPath] = value
                return variant
            }
        }
    }
}
