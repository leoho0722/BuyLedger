//
//  LaunchSituation.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// 一種啟動的狀況與預期的下一步
struct LaunchSituation: CustomTestStringConvertible, Sendable {

    // MARK: - Properties

    /// 狀況的說明
    let testDescription: String

    /// 啟動時看到的狀況
    let facts: LaunchFacts

    /// 預期的下一步
    let decision: LaunchDecision

    /// 全部的狀況
    static let situations = unusableStateSituations
        + legacyPrimarySituations
        + emptyLegacyStoreSituations
        + unavailableSharedSituations
        + landingSituations

    /// 狀態檔不能用
    private static let unusableStateSituations: [LaunchSituation] = [
        LaunchSituation(
            "狀態檔由較新的版本寫入",
            LaunchFacts(stateAccess: .newerSchema(version: 2)),
            .block(.newerState)
        ),
        LaunchSituation(
            "狀態檔讀不到",
            LaunchFacts(stateAccess: .unreadable),
            .block(.stateFileUnavailable)
        ),
        LaunchSituation(
            "沒有狀態檔，還沒開啟資料庫",
            LaunchFacts(stateAccess: .notEstablished),
            .perform(.openLedger)
        ),
        LaunchSituation(
            "沒有狀態檔，沒有共用資料庫",
            LaunchFacts(stateAccess: .notEstablished, ledgerAccess: .missing),
            .perform(.establishState)
        ),
        LaunchSituation(
            "寫不出狀態檔，沒有共用資料庫",
            LaunchFacts(
                stateAccess: .notEstablished,
                ledgerAccess: .missing,
                attemptedSteps: [.openLedger, .establishState]
            ),
            .enter
        ),
        LaunchSituation(
            "寫不出狀態檔，共用資料庫切換過而沒有寫回",
            LaunchFacts(
                stateAccess: .notEstablished,
                ledgerAccess: .readable(makeStatus(switchedAt: 2_000)),
                attemptedSteps: [.openLedger, .establishState]
            ),
            .block(.stateFileUnavailable)
        ),
        LaunchSituation(
            "寫不出狀態檔，共用資料庫打不開",
            LaunchFacts(
                stateAccess: .notEstablished,
                ledgerAccess: .unopenable,
                attemptedSteps: [.openLedger, .establishState]
            ),
            .block(.stateFileUnavailable)
        ),
        LaunchSituation(
            "沒有狀態檔，開啟資料庫時連續終止",
            LaunchFacts(stateAccess: .notEstablished, isLedgerSuspended: true),
            .block(.stateFileUnavailable)
        ),
    ]

    /// SwiftData 是主要來源
    private static let legacyPrimarySituations: [LaunchSituation] = [
        LaunchSituation(
            "SwiftData 為主，開啟資料庫時連續終止",
            LaunchFacts(stateAccess: .established(makeState()), isLedgerSuspended: true),
            .perform(.protectLedger)
        ),
        LaunchSituation(
            "SwiftData 為主，開啟資料庫時連續終止，已經保護共用資料庫",
            LaunchFacts(
                stateAccess: .established(makeState()),
                isLedgerSuspended: true,
                attemptedSteps: [.protectLedger]
            ),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主，移開沒有做完，開啟資料庫時連續終止",
            LaunchFacts(
                stateAccess: .established(makeState(movingAsideTo: "backup")),
                isLedgerSuspended: true
            ),
            .perform(.protectLedger)
        ),
        LaunchSituation(
            "SwiftData 為主，移開沒有做完",
            LaunchFacts(stateAccess: .established(makeState(movingAsideTo: "backup"))),
            .perform(.moveAside)
        ),
        LaunchSituation(
            "SwiftData 為主，移開做不完",
            LaunchFacts(
                stateAccess: .established(makeState(movingAsideTo: "backup")),
                attemptedSteps: [.moveAside]
            ),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主，還沒開啟資料庫",
            LaunchFacts(stateAccess: .established(makeState())),
            .perform(.openLedger)
        ),
        LaunchSituation(
            "SwiftData 為主，沒有共用資料庫",
            LaunchFacts(stateAccess: .established(makeState()), ledgerAccess: .missing),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主，共用資料庫打不開",
            LaunchFacts(stateAccess: .established(makeState()), ledgerAccess: .unopenable),
            .perform(.moveAside)
        ),
        LaunchSituation(
            "SwiftData 為主，共用資料庫打不開，保留的份數到了上限",
            LaunchFacts(
                stateAccess: .established(makeState()),
                ledgerAccess: .unopenable,
                canMoveAsideAutomatically: false
            ),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主，兩邊記錄的落地時間相同",
            LaunchFacts(
                stateAccess: .established(makeState(landedAt: 3_000)),
                ledgerAccess: .readable(
                    makeStatus(switchedAt: 2_000, landedAt: 3_000, orderCount: 0)
                )
            ),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主，共用資料庫沒有落地時間",
            LaunchFacts(
                stateAccess: .established(makeState(landedAt: 3_000)),
                ledgerAccess: .readable(makeStatus(switchedAt: 2_000))
            ),
            .perform(.repairLandingRecord)
        ),
        LaunchSituation(
            "SwiftData 為主，落地時間補寫不進去",
            LaunchFacts(
                stateAccess: .established(makeState(landedAt: 3_000)),
                ledgerAccess: .readable(makeStatus(switchedAt: 2_000, orderCount: 0)),
                attemptedSteps: [.openLedger, .repairLandingRecord]
            ),
            .enter
        ),
    ]

    /// SwiftData 是主要來源，它可能沒有訂單而共用資料庫有
    private static let emptyLegacyStoreSituations: [LaunchSituation] = [
        LaunchSituation(
            "SwiftData 為主，共用資料庫有訂單，還沒計算 SwiftData 的",
            makeLegacyFacts(),
            .perform(.countLegacyOrders)
        ),
        LaunchSituation(
            "SwiftData 為主，落地時間補寫不進去，還沒計算 SwiftData 的訂單",
            LaunchFacts(
                stateAccess: .established(makeState(landedAt: 3_000)),
                ledgerAccess: .readable(makeStatus(switchedAt: 2_000)),
                attemptedSteps: [.openLedger, .repairLandingRecord]
            ),
            .perform(.countLegacyOrders)
        ),
        LaunchSituation(
            "SwiftData 為主，兩邊都有訂單",
            makeLegacyFacts(legacyOrders: .counted(1)),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主，兩邊都沒有訂單",
            makeLegacyFacts(makeStatus(orderCount: 0), legacyOrders: .counted(0)),
            .enter
        ),
        LaunchSituation(
            "SwiftData 為主而沒有訂單，共用資料庫有",
            makeLegacyFacts(legacyOrders: .counted(0)),
            .block(.legacyStoreEmpty(canRestore: true))
        ),
        LaunchSituation(
            "SwiftData 為主而沒有訂單，共用資料庫有但沒有匯入完成的標記",
            makeLegacyFacts(makeStatus(importCompletedAt: nil), legacyOrders: .counted(0)),
            .block(.legacyStoreEmpty(canRestore: false))
        ),
        LaunchSituation(
            "SwiftData 為主，讀不到它的訂單筆數",
            makeLegacyFacts(legacyOrders: .unreadable),
            .enter
        ),
    ]

    /// 共用資料庫是主要來源，但不能使用
    private static let unavailableSharedSituations: [LaunchSituation] = [
        LaunchSituation(
            "共用資料庫為主，開啟時連續終止",
            LaunchFacts(stateAccess: .established(sharedState), isLedgerSuspended: true),
            .block(.sharedUnavailable(.repeatedInterruptions))
        ),
        LaunchSituation(
            "共用資料庫為主，還沒開啟",
            LaunchFacts(stateAccess: .established(sharedState)),
            .perform(.openLedger)
        ),
        makeUnavailableSituation("找不到檔案", .missing, cause: .fileMissing),
        makeUnavailableSituation("由較新的版本寫入", .newerSchema, cause: .newerSchema),
        makeUnavailableSituation("打不開", .unopenable, cause: .unreadable),
        makeUnavailableSituation("讀不出遷移狀態", .unreadable, cause: .unreadable),
        LaunchSituation(
            "共用資料庫為主，還沒檢查檔案",
            makeSharedFacts(isLedgerIntact: nil),
            .perform(.checkLedger)
        ),
        LaunchSituation(
            "共用資料庫為主，內容毀損",
            makeSharedFacts(isLedgerIntact: false),
            .block(.sharedUnavailable(.damaged))
        ),
        LaunchSituation(
            "推斷以共用資料庫為主，之後讀得到它的紀錄",
            makeSharedFacts(state: unconfirmedState, isLedgerIntact: nil),
            .perform(.establishState)
        ),
        LaunchSituation(
            "推斷以共用資料庫為主，重新推斷的結果寫不進去",
            makeSharedFacts(
                state: unconfirmedState,
                isLedgerIntact: nil,
                attemptedSteps: [.establishState]
            ),
            .block(.stateFileUnavailable)
        ),
        LaunchSituation(
            "共用資料庫為主，沒有匯入完成的標記",
            makeSharedFacts(makeStatus(importCompletedAt: nil, orderCount: 3)),
            .block(.sharedUnavailable(.importNotCompleted))
        ),
        LaunchSituation(
            "共用資料庫為主而沒有訂單，還沒計算 SwiftData 的",
            makeSharedFacts(makeStatus(orderCount: 0)),
            .perform(.countLegacyOrders)
        ),
        LaunchSituation(
            "共用資料庫為主，沒有訂單而 SwiftData 有",
            makeSharedFacts(
                makeStatus(orderCount: 0),
                legacyOrders: .counted(3),
                attemptedSteps: [.countLegacyOrders]
            ),
            .block(.sharedUnavailable(.ordersMissing))
        ),
        LaunchSituation(
            "共用資料庫為主，沒有訂單而讀不到 SwiftData 的筆數",
            makeSharedFacts(
                makeStatus(orderCount: 0),
                legacyOrders: .unreadable,
                attemptedSteps: [.countLegacyOrders]
            ),
            .block(.sharedUnavailable(.ordersMissing))
        ),
    ]

    /// 共用資料庫是主要來源，也可以使用
    private static let landingSituations: [LaunchSituation] = [
        LaunchSituation("沒有落地過", makeSharedFacts(), .perform(.land)),
        LaunchSituation(
            "兩邊都沒有訂單",
            makeSharedFacts(
                makeStatus(orderCount: 0),
                legacyOrders: .counted(0),
                attemptedSteps: [.countLegacyOrders]
            ),
            .perform(.land)
        ),
        LaunchSituation(
            "落地中斷過一次",
            makeSharedFacts(makeStatus(attemptCount: 1)),
            .perform(.land)
        ),
        LaunchSituation(
            "落地中斷過兩次",
            makeSharedFacts(makeStatus(attemptCount: 2)),
            .block(.landingFailed(.interrupted, attemptCount: 2))
        ),
        LaunchSituation(
            "落地試過兩次，上一次有照片找不到",
            makeSharedFacts(
                makeStatus(attemptCount: 2, landingFailure: .photosMissing(orderIDs: ["A0005"]))
            ),
            .block(.landingFailed(.photosMissing(orderIDs: ["A0005"]), attemptCount: 2))
        ),
        LaunchSituation(
            "落地中斷過兩次，使用者要求重試",
            makeSharedFacts(makeStatus(attemptCount: 2), isRetrying: true),
            .perform(.land)
        ),
        LaunchSituation(
            "這次落地沒有完成",
            makeSharedFacts(
                makeStatus(attemptCount: 1),
                attemptedSteps: [.land],
                landingBlockReason: .landingFailed(.notEqual, attemptCount: 1)
            ),
            .block(.landingFailed(.notEqual, attemptCount: 1))
        ),
        LaunchSituation(
            "這次落地做完卻仍以共用資料庫為主",
            makeSharedFacts(makeStatus(attemptCount: 1), attemptedSteps: [.land]),
            .block(.landingFailed(.failed, attemptCount: 1))
        ),
    ]

    /// 以共用資料庫為主的狀態檔
    private static let sharedState = MigrationState(
        primaryStore: .shared,
        writerBuild: "430",
        hasUnlandedSharedData: true,
        switchedAt: EpochMilliseconds(2_000)
    )

    /// 沒有狀態檔又打不開共用資料庫時推斷出來的狀態檔，沒有切換的時間
    private static let unconfirmedState = MigrationState(
        primaryStore: .shared,
        writerBuild: "430",
        hasUnlandedSharedData: true
    )

    // MARK: - Init

    /// 依說明、狀況、結果的順序建立
    ///
    /// - Parameters:
    ///   - description: 狀況的說明
    ///   - facts: 啟動時看到的狀況
    ///   - decision: 預期的下一步
    init(_ description: String, _ facts: LaunchFacts, _ decision: LaunchDecision) {
        testDescription = description
        self.facts = facts
        self.decision = decision
    }
}

// MARK: - Private Method

private extension LaunchSituation {

    /// 建立以 SwiftData 為主的狀態檔
    ///
    /// - Parameters:
    ///   - directoryName: 沒有做完的移開目標，沒有時為 `nil`
    ///   - landedAt: 落地的時間，沒有落地過時為 `nil`
    /// - Returns: 狀態檔的內容
    static func makeState(
        movingAsideTo directoryName: String? = nil,
        landedAt: Int64? = nil
    ) -> MigrationState {
        MigrationState(
            primaryStore: .swiftData,
            writerBuild: "424",
            hasUnlandedSharedData: false,
            pendingMoveAsideDirectoryName: directoryName,
            landedAt: landedAt.map { EpochMilliseconds($0) }
        )
    }

    /// 建立共用資料庫的遷移狀態
    ///
    /// - Parameters:
    ///   - importCompletedAt: 匯入完成的時間
    ///   - switchedAt: 改用共用資料庫為主的時間
    ///   - landedAt: 落地的時間
    ///   - orderCount: 訂單筆數
    ///   - attemptCount: 落地開始過幾次
    ///   - landingFailure: 上一次落地停下的原因，沒有記錄時為 `nil`
    /// - Returns: 遷移狀態
    static func makeStatus(
        importCompletedAt: Int64? = 1_000,
        switchedAt: Int64? = nil,
        landedAt: Int64? = nil,
        orderCount: Int = 3,
        attemptCount: Int = 0,
        landingFailure: LandingFailure? = nil
    ) -> SharedLedgerStatus {
        SharedLedgerStatus(
            importCompletedAt: importCompletedAt.map { EpochMilliseconds($0) },
            lastImportOutcome: nil,
            consecutiveImportFailures: 0,
            switchedAt: switchedAt.map { EpochMilliseconds($0) },
            landedAt: landedAt.map { EpochMilliseconds($0) },
            recordCounts: [.order: orderCount],
            issues: [],
            landing: .init(attemptCount: attemptCount, failure: landingFailure)
        )
    }

    /// 建立以 SwiftData 為主，也讀得出共用資料庫遷移狀態的狀況
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - legacyOrders: SwiftData 的訂單筆數
    /// - Returns: 啟動時的狀況
    static func makeLegacyFacts(
        _ status: SharedLedgerStatus = makeStatus(),
        legacyOrders: LaunchFacts.LegacyOrderCount = .notCounted
    ) -> LaunchFacts {
        LaunchFacts(
            stateAccess: .established(makeState()),
            ledgerAccess: .readable(status),
            legacyOrders: legacyOrders,
            attemptedSteps: legacyOrders == .notCounted ? [] : [.countLegacyOrders]
        )
    }

    /// 建立以共用資料庫為主，也讀得出遷移狀態的狀況
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    ///   - isLedgerIntact: 共用資料庫的檔案是否沒有毀損，還沒檢查時為 `nil`
    ///   - legacyOrders: SwiftData 的訂單筆數
    ///   - attemptedSteps: 這次判斷做過的步驟
    ///   - landingBlockReason: 這次落地沒有完成的原因
    ///   - isRetrying: 是否由使用者要求重試
    /// - Returns: 啟動時的狀況
    static func makeSharedFacts(
        _ status: SharedLedgerStatus = makeStatus(),
        state: MigrationState = sharedState,
        isLedgerIntact: Bool? = true,
        legacyOrders: LaunchFacts.LegacyOrderCount = .notCounted,
        attemptedSteps: Set<LaunchStep> = [],
        landingBlockReason: LaunchBlockReason? = nil,
        isRetrying: Bool = false
    ) -> LaunchFacts {
        LaunchFacts(
            stateAccess: .established(state),
            ledgerAccess: .readable(status),
            isLedgerIntact: isLedgerIntact,
            legacyOrders: legacyOrders,
            attemptedSteps: attemptedSteps,
            landingBlockReason: landingBlockReason,
            isRetrying: isRetrying
        )
    }

    /// 建立共用資料庫為主卻不能使用的狀況
    ///
    /// - Parameters:
    ///   - description: 狀況的說明
    ///   - access: 共用資料庫的開啟結果
    ///   - cause: 預期顯示的原因
    /// - Returns: 狀況與預期的阻擋原因
    static func makeUnavailableSituation(
        _ description: String,
        _ access: SharedLedgerAccess,
        cause: SharedUnavailableCause
    ) -> LaunchSituation {
        LaunchSituation(
            "共用資料庫為主，\(description)",
            LaunchFacts(stateAccess: .established(sharedState), ledgerAccess: access),
            .block(.sharedUnavailable(cause))
        )
    }
}
