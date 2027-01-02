//
//  LaunchSituationCases.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/31.
//

@testable import BuyLedger

/// 列出啟動時的狀況與停在阻擋畫面的出口，供 `LaunchDecider` 的測試逐一確認
struct LaunchSituationCases {

    // MARK: - Properties

    /// 和切換同時記下的退役
    private let retirement = LegacyStoreRetirement(
        stoppedAt: EpochMilliseconds(2_000),
        dataThrough: EpochMilliseconds(2_000)
    )

    /// 早於切換的退役，之後以空白帳本開始才會是這樣
    private let earlierRetirement = LegacyStoreRetirement(
        stoppedAt: EpochMilliseconds(1_500),
        dataThrough: EpochMilliseconds(1_500)
    )

    /// 沒有狀態檔又打不開共用資料庫時推斷出來的狀態檔，沒有切換的時間
    private let unconfirmedState = MigrationState(
        primaryStore: .shared,
        writerBuild: "430",
        hasUnlandedSharedData: true
    )
}

// MARK: - Computed Properties

extension LaunchSituationCases {

    /// 全部的狀況
    var situations: [LaunchSituation] {
        unusableStateSituations
            + pendingImportSituations
            + emptyLegacyStoreSituations
            + newInstallationSituations
            + retiredStoreSituations
            + unavailableSharedSituations
            + switchSituations
            + switchedSituations
    }

    /// 停在阻擋畫面的每一種出口，以及使用者重試時的下一步
    var exits: [LaunchSituation.Exit] {
        stateFileExits + suspendedExits + sharedStoreExits + switchExits
    }
}

// MARK: - Private Method

private extension LaunchSituationCases {

    /// 狀態檔不能用
    var unusableStateSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "狀態檔由較新的版本寫入",
                LaunchConditions(stateAccess: .newerSchema(version: 2)),
                .block(.newerState)
            ),
            LaunchSituation(
                "狀態檔讀不到，還沒開啟資料庫",
                LaunchConditions(stateAccess: .unreadable),
                .perform(.openLedger)
            ),
            LaunchSituation(
                "狀態檔讀不到，讀得到共用資料庫的紀錄",
                LaunchConditions(
                    stateAccess: .unreadable,
                    ledgerAccess: .readable(makeStatus(switchedAt: 2_000))
                ),
                .block(.stateFileUnreadable(canRebuildFromLedger: true))
            ),
            LaunchSituation(
                "狀態檔讀不到，共用資料庫記著 SwiftData 已經退役",
                LaunchConditions(
                    stateAccess: .unreadable,
                    ledgerAccess: .readable(
                        makeStatus(importCompletedAt: nil, orderCount: 0, retirement: retirement)
                    )
                ),
                .block(.stateFileUnreadable(canRebuildFromLedger: true))
            ),
            LaunchSituation(
                "狀態檔讀不到，共用資料庫只匯入過",
                LaunchConditions(stateAccess: .unreadable, ledgerAccess: .readable(makeStatus())),
                .block(.stateFileUnreadable(canRebuildFromLedger: false))
            ),
            LaunchSituation(
                "狀態檔讀不到，也讀不到共用資料庫的紀錄",
                LaunchConditions(stateAccess: .unreadable, ledgerAccess: .unreadable),
                .block(.stateFileUnreadable(canRebuildFromLedger: false))
            ),
            LaunchSituation(
                "狀態檔讀不到，開啟資料庫時連續終止",
                LaunchConditions(stateAccess: .unreadable, isLedgerSuspended: true),
                .block(.stateFileUnreadable(canRebuildFromLedger: false))
            ),
            LaunchSituation(
                "沒有狀態檔，還沒開啟資料庫",
                LaunchConditions(stateAccess: .notEstablished),
                .perform(.openLedger)
            ),
            LaunchSituation(
                "沒有狀態檔，沒有共用資料庫",
                LaunchConditions(stateAccess: .notEstablished, ledgerAccess: .missing),
                .perform(.establishState)
            ),
            LaunchSituation(
                "寫不出狀態檔，沒有共用資料庫",
                LaunchConditions(
                    stateAccess: .notEstablished,
                    ledgerAccess: .missing,
                    attemptedSteps: [.openLedger, .establishState]
                ),
                .block(.stateFileUnwritable)
            ),
            LaunchSituation(
                "寫不出狀態檔，共用資料庫切換過而沒有寫回",
                LaunchConditions(
                    stateAccess: .notEstablished,
                    ledgerAccess: .readable(makeStatus(switchedAt: 2_000)),
                    attemptedSteps: [.openLedger, .establishState]
                ),
                .block(.stateFileUnwritable)
            ),
            LaunchSituation(
                "寫不出狀態檔，共用資料庫打不開",
                LaunchConditions(
                    stateAccess: .notEstablished,
                    ledgerAccess: .unopenable,
                    attemptedSteps: [.openLedger, .establishState]
                ),
                .block(.stateFileUnwritable)
            ),
            LaunchSituation(
                "沒有狀態檔，開啟資料庫時連續終止",
                LaunchConditions(stateAccess: .notEstablished, isLedgerSuspended: true),
                .perform(.establishState)
            ),
            LaunchSituation(
                "沒有狀態檔，開啟資料庫時連續終止，寫不出狀態檔",
                LaunchConditions(
                    stateAccess: .notEstablished,
                    isLedgerSuspended: true,
                    attemptedSteps: [.establishState]
                ),
                .block(.stateFileUnwritable)
            ),
            LaunchSituation(
                "沒有狀態檔，開啟資料庫時連續終止，使用者重試",
                LaunchConditions(
                    stateAccess: .notEstablished,
                    isLedgerSuspended: true,
                    allowances: LaunchResolution.retry.allowances
                ),
                .perform(.openLedger)
            ),
        ]
    }

    /// SwiftData 等著匯入
    var pendingImportSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "等著匯入，還沒開啟 SwiftData",
                LaunchConditions(stateAccess: .established(makeState()), legacyStore: .notOpened),
                .perform(.openLegacyStore)
            ),
            LaunchSituation(
                "等著匯入，SwiftData 打不開",
                LaunchConditions(stateAccess: .established(makeState()), legacyStore: .unopenable),
                .requireLegacyStoreRecovery
            ),
            LaunchSituation(
                "等著匯入，開啟共用資料庫時連續終止",
                makeSuspendedConditions(),
                .perform(.countLegacyOrders)
            ),
            LaunchSituation(
                "等著匯入，開啟共用資料庫時連續終止，已經計算 SwiftData 的訂單",
                makeSuspendedConditions(legacyOrders: .counted(3)),
                .perform(.protectLedger)
            ),
            LaunchSituation(
                "等著匯入，移開沒有做完，開啟共用資料庫時連續終止",
                LaunchConditions(
                    stateAccess: .established(makeState(movingAsideTo: "backup")),
                    legacyStore: .opened,
                    isLedgerSuspended: true
                ),
                .block(.moveAsideUnfinished)
            ),
            LaunchSituation(
                "等著匯入，移開沒有做完，還沒開啟 SwiftData",
                LaunchConditions(
                    stateAccess: .established(makeState(movingAsideTo: "backup")),
                    legacyStore: .notOpened
                ),
                .perform(.moveAside)
            ),
            LaunchSituation(
                "等著匯入，移開做不完",
                makePendingConditions(
                    .notOpened,
                    state: makeState(movingAsideTo: "backup"),
                    attemptedSteps: [.moveAside]
                ),
                .block(.moveAsideUnfinished)
            ),
            LaunchSituation(
                "等著匯入，還沒開啟共用資料庫",
                makePendingConditions(.notOpened),
                .perform(.openLedger)
            ),
            LaunchSituation(
                "等著匯入，共用資料庫打不開，還沒計算 SwiftData 的訂單",
                makePendingConditions(.unopenable),
                .perform(.countLegacyOrders)
            ),
            LaunchSituation(
                "等著匯入，共用資料庫打不開，SwiftData 有訂單",
                makePendingConditions(.unopenable, legacyOrders: .counted(1)),
                .perform(.moveAside)
            ),
            LaunchSituation(
                "等著匯入，共用資料庫打不開，SwiftData 沒有訂單",
                makePendingConditions(.unopenable, legacyOrders: .counted(0)),
                .block(.switchNotCompleted(.sharedLedgerUnreadable))
            ),
            LaunchSituation(
                "等著匯入，共用資料庫由較新的版本寫入，SwiftData 沒有訂單",
                makePendingConditions(.newerSchema, legacyOrders: .counted(0)),
                .block(.switchNotCompleted(.sharedLedgerUnreadable))
            ),
            LaunchSituation(
                "等著匯入，共用資料庫打不開，讀不到 SwiftData 的訂單筆數",
                makePendingConditions(.unopenable, legacyOrders: .unreadable),
                .block(.switchNotCompleted(.legacyStoreUnavailable))
            ),
            LaunchSituation(
                "等著匯入，共用資料庫打不開，保留的份數到了上限",
                makePendingConditions(
                    .unopenable,
                    legacyOrders: .counted(1),
                    canMoveAsideAutomatically: false
                ),
                .block(.switchNotCompleted(.tooManyMovedAsideCopies))
            ),
            LaunchSituation(
                "等著匯入，兩邊記錄的改回的時間相同",
                makePendingConditions(
                    .readable(makeStatus(switchedAt: 2_000, landedAt: 3_000, orderCount: 0)),
                    state: makeState(landedAt: 3_000),
                    ledgerIntegrity: .unchecked
                ),
                .perform(.checkLedger)
            ),
            LaunchSituation(
                "等著匯入，共用資料庫沒有改回的時間",
                makePendingConditions(
                    .readable(makeStatus(switchedAt: 2_000)),
                    state: makeState(landedAt: 3_000)
                ),
                .perform(.repairLandingRecord)
            ),
            LaunchSituation(
                "等著匯入，改回的時間補寫不進去",
                makePendingConditions(
                    .readable(makeStatus(switchedAt: 2_000, orderCount: 0)),
                    state: makeState(landedAt: 3_000),
                    ledgerIntegrity: .unchecked,
                    attemptedSteps: [.openLedger, .repairLandingRecord]
                ),
                .perform(.checkLedger)
            ),
        ]
    }

    /// SwiftData 等著匯入，它可能沒有訂單而共用資料庫有
    var emptyLegacyStoreSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "等著匯入，改回的時間補寫不進去，還沒計算 SwiftData 的訂單",
                makePendingConditions(
                    .readable(makeStatus(switchedAt: 2_000)),
                    state: makeState(landedAt: 3_000),
                    attemptedSteps: [.openLedger, .repairLandingRecord]
                ),
                .perform(.countLegacyOrders)
            ),
            LaunchSituation(
                "等著匯入，兩邊都沒有訂單",
                makePendingConditions(
                    .readable(makeStatus(orderCount: 0)),
                    legacyOrders: .counted(0)
                ),
                .perform(.switchPrimary)
            ),
            LaunchSituation(
                "SwiftData 沒有訂單，共用資料庫有但沒有任何完成標記",
                makePendingConditions(
                    .readable(makeStatus(importCompletedAt: nil)),
                    legacyOrders: .counted(0)
                ),
                .block(.legacyStoreEmpty(canRestore: false))
            ),
            LaunchSituation(
                "SwiftData 沒有訂單而共用資料庫有，還沒檢查共用資料庫的檔案",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .unchecked,
                    legacyOrders: .counted(0)
                ),
                .perform(.checkLedger)
            ),
            LaunchSituation(
                "SwiftData 沒有訂單而共用資料庫有，共用資料庫的內容毀損",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .counted(0)
                ),
                .block(.switchNotCompleted(.sharedLedgerUnreadable))
            ),
            LaunchSituation(
                "SwiftData 沒有訂單而共用資料庫有，共用資料庫沒有檢查完",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .notCompleted,
                    legacyOrders: .counted(0)
                ),
                .block(.switchNotCompleted(.sharedLedgerUnreadable))
            ),
        ]
    }

    /// 裝置上沒有 SwiftData，也沒有退役的紀錄
    var newInstallationSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "新安裝，還沒開啟共用資料庫",
                makeInstallationConditions(.notOpened),
                .perform(.openLedger)
            ),
            LaunchSituation(
                "新安裝，開啟共用資料庫時連續終止",
                makeInstallationConditions(.notOpened, isLedgerSuspended: true),
                .block(.sharedUnavailable(.repeatedInterruptions))
            ),
            LaunchSituation(
                "新安裝，還沒有共用資料庫",
                makeInstallationConditions(.missing),
                .perform(.createLedger)
            ),
            LaunchSituation(
                "新安裝，建立不出共用資料庫",
                makeInstallationConditions(.missing, attemptedSteps: [.createLedger]),
                .block(.sharedUnavailable(.notCreated))
            ),
            LaunchSituation(
                "新安裝，共用資料庫由較新的版本寫入",
                makeInstallationConditions(.newerSchema),
                .block(.sharedUnavailable(.newerSchema))
            ),
            LaunchSituation(
                "新安裝，共用資料庫打不開",
                makeInstallationConditions(.unopenable),
                .block(.sharedUnavailable(.unreadable))
            ),
            LaunchSituation(
                "新安裝，還沒檢查共用資料庫的檔案",
                makeInstallationConditions(
                    .readable(makeStatus(importCompletedAt: nil, orderCount: 0)),
                    ledgerIntegrity: .unchecked
                ),
                .perform(.checkLedger)
            ),
            LaunchSituation(
                "新安裝，共用資料庫的內容毀損",
                makeInstallationConditions(
                    .readable(makeStatus(importCompletedAt: nil, orderCount: 0)),
                    ledgerIntegrity: .damaged
                ),
                .block(.sharedUnavailable(.damaged))
            ),
            LaunchSituation(
                "新安裝，共用資料庫沒有檢查完",
                makeInstallationConditions(
                    .readable(makeStatus(importCompletedAt: nil, orderCount: 0)),
                    ledgerIntegrity: .notCompleted
                ),
                .block(.sharedUnavailable(.unreadable))
            ),
            LaunchSituation(
                "新安裝，共用資料庫是空的",
                makeInstallationConditions(
                    .readable(makeStatus(importCompletedAt: nil, orderCount: 0))
                ),
                .perform(.recordNewInstallation)
            ),
            LaunchSituation(
                "新安裝，記不下以共用資料庫為主",
                makeInstallationConditions(
                    .readable(makeStatus(importCompletedAt: nil, orderCount: 0)),
                    attemptedSteps: [.recordNewInstallation]
                ),
                .block(.stateFileUnwritable)
            ),
            LaunchSituation(
                "裝置上沒有 SwiftData，共用資料庫有匯入過的訂單",
                makeInstallationConditions(.readable(makeStatus())),
                .block(.legacyStoreEmpty(canRestore: true))
            ),
            LaunchSituation(
                "裝置上沒有 SwiftData，共用資料庫有訂單而沒有任何完成標記",
                makeInstallationConditions(.readable(makeStatus(importCompletedAt: nil))),
                .block(.legacyStoreEmpty(canRestore: false))
            ),
        ]
    }

    /// SwiftData 已經退役，共用資料庫又不是主要來源
    var retiredStoreSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "已經退役，還沒開啟共用資料庫",
                makeRetiredConditions(.notOpened),
                .perform(.openLedger)
            ),
            LaunchSituation(
                "已經退役，開啟共用資料庫時連續終止",
                makeRetiredConditions(.notOpened, isLedgerSuspended: true),
                .block(.legacyStoreRetired)
            ),
            LaunchSituation(
                "已經退役，沒有共用資料庫",
                makeRetiredConditions(.missing),
                .block(.legacyStoreRetired)
            ),
            LaunchSituation(
                "已經退役，移開之後的共用資料庫是空的",
                makeRetiredConditions(.readable(makeStatus(importCompletedAt: nil, orderCount: 0))),
                .block(.legacyStoreRetired)
            ),
            LaunchSituation(
                "已經退役，裝置上也沒有 SwiftData",
                makeRetiredConditions(.missing, legacyStore: .missing),
                .block(.legacyStoreRetired)
            ),
            LaunchSituation(
                "已經退役，移開沒有做完",
                makeRetiredConditions(.notOpened, state: makeRetiredState(movingAsideTo: "backup")),
                .perform(.moveAside)
            ),
            LaunchSituation(
                "退役之後又改回以 SwiftData 為主",
                makeRetiredConditions(.notOpened, state: makeRetiredState(landedAt: 2_500)),
                .perform(.openLegacyStore)
            ),
        ]
    }

    /// 共用資料庫是主要來源，但不能使用
    var unavailableSharedSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "共用資料庫為主，開啟時連續終止",
                LaunchConditions(
                    stateAccess: .established(makeSwitchedState()),
                    isLedgerSuspended: true
                ),
                .block(.sharedUnavailable(.repeatedInterruptions))
            ),
            LaunchSituation(
                "共用資料庫為主，還沒開啟",
                LaunchConditions(stateAccess: .established(makeSwitchedState())),
                .perform(.openLedger)
            ),
            makeUnavailableSituation("找不到檔案", .missing, cause: .fileMissing),
            makeUnavailableSituation("由較新的版本寫入", .newerSchema, cause: .newerSchema),
            makeUnavailableSituation("打不開", .unopenable, cause: .unreadable),
            makeUnavailableSituation("讀不出遷移狀態", .unreadable, cause: .unreadable),
            LaunchSituation(
                "共用資料庫為主，還沒檢查檔案",
                makeSharedConditions(ledgerIntegrity: .unchecked),
                .perform(.checkLedger)
            ),
            LaunchSituation(
                "共用資料庫為主，內容毀損",
                makeSharedConditions(ledgerIntegrity: .damaged),
                .block(.sharedUnavailable(.damaged))
            ),
            LaunchSituation(
                "共用資料庫為主，沒有檢查完",
                makeSharedConditions(ledgerIntegrity: .notCompleted),
                .block(.sharedUnavailable(.unreadable))
            ),
            LaunchSituation(
                "推斷以共用資料庫為主，之後讀得到它的紀錄",
                makeSharedConditions(state: unconfirmedState, ledgerIntegrity: .unchecked),
                .perform(.establishState)
            ),
            LaunchSituation(
                "推斷以共用資料庫為主，重新推斷的結果寫不進去",
                makeSharedConditions(
                    state: unconfirmedState,
                    ledgerIntegrity: .unchecked,
                    attemptedSteps: [.establishState]
                ),
                .block(.stateFileUnwritable)
            ),
            LaunchSituation(
                "共用資料庫為主，沒有任何完成標記",
                makeSharedConditions(makeStatus(importCompletedAt: nil, orderCount: 3)),
                .block(.sharedUnavailable(.importNotCompleted))
            ),
        ]
    }

    /// 還沒切換，依共用資料庫的狀況決定能不能切換
    var switchSituations: [LaunchSituation] {
        [
            LaunchSituation(
                "還沒切換，沒有共用資料庫",
                makePendingConditions(.missing),
                .perform(.switchPrimary)
            ),
            LaunchSituation(
                "還沒切換，共用資料庫有訂單，還沒計算 SwiftData 的",
                makePendingConditions(.readable(makeStatus())),
                .perform(.countLegacyOrders)
            ),
            LaunchSituation(
                "還沒切換，兩邊都有訂單",
                makePendingConditions(.readable(makeStatus()), legacyOrders: .counted(1)),
                .perform(.switchPrimary)
            ),
            LaunchSituation(
                "還沒切換，還沒檢查共用資料庫的檔案",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .unchecked,
                    legacyOrders: .counted(1)
                ),
                .perform(.checkLedger)
            ),
            LaunchSituation(
                "還沒切換，共用資料庫的內容毀損",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .counted(1)
                ),
                .perform(.moveAside)
            ),
            LaunchSituation(
                "還沒切換，共用資料庫的內容毀損而且沒有訂單",
                makePendingConditions(
                    .readable(makeStatus(orderCount: 0)),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .notCounted
                ),
                .perform(.moveAside)
            ),
            LaunchSituation(
                "還沒切換，共用資料庫的內容毀損而移不開",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .counted(1),
                    attemptedSteps: [.moveAside]
                ),
                .block(.switchNotCompleted(.sharedLedgerUnreadable))
            ),
            LaunchSituation(
                "還沒切換，共用資料庫的內容毀損，保留的份數到了上限",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .counted(1),
                    canMoveAsideAutomatically: false
                ),
                .block(.switchNotCompleted(.tooManyMovedAsideCopies))
            ),
            LaunchSituation(
                "還沒切換，共用資料庫的內容毀損，讀不到 SwiftData 的訂單筆數",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .unreadable
                ),
                .block(.switchNotCompleted(.legacyStoreUnavailable))
            ),
            LaunchSituation(
                "還沒切換，共用資料庫沒有檢查完",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .notCompleted,
                    legacyOrders: .counted(1)
                ),
                .block(.switchNotCompleted(.sharedLedgerUnreadable))
            ),
            LaunchSituation(
                "還沒切換，共用資料庫沒有檢查完，讀不到 SwiftData 的訂單筆數",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .notCompleted,
                    legacyOrders: .unreadable
                ),
                .block(.switchNotCompleted(.legacyStoreUnavailable))
            ),
            LaunchSituation(
                "還沒切換，讀不到 SwiftData 的訂單筆數",
                makePendingConditions(.readable(makeStatus()), legacyOrders: .unreadable),
                .perform(.switchPrimary)
            ),
            LaunchSituation(
                "還沒切換，SwiftData 沒有訂單而共用資料庫有",
                makePendingConditions(.readable(makeStatus()), legacyOrders: .counted(0)),
                .block(.legacyStoreEmpty(canRestore: true))
            ),
            LaunchSituation(
                "還沒切換，匯入失敗過兩次",
                makePendingConditions(.readable(makeStatus(orderCount: 0, importFailureCount: 2))),
                .perform(.switchPrimary)
            ),
            LaunchSituation(
                "還沒切換，匯入連續失敗三次",
                makePendingConditions(.readable(makeStatus(orderCount: 0, importFailureCount: 3))),
                .block(.switchNotCompleted(.repeatedFailures))
            ),
            LaunchSituation(
                "還沒切換，匯入連續失敗四次",
                makePendingConditions(.readable(makeStatus(orderCount: 0, importFailureCount: 4))),
                .block(.switchNotCompleted(.repeatedFailures))
            ),
            LaunchSituation(
                "還沒切換，中斷過四次",
                makePendingConditions(.missing, state: makeState(unfinishedImportCount: 4)),
                .perform(.switchPrimary)
            ),
            LaunchSituation(
                "還沒切換，連續中斷五次",
                makePendingConditions(.missing, state: makeState(unfinishedImportCount: 5)),
                .block(.switchNotCompleted(.repeatedInterruptions))
            ),
            LaunchSituation(
                "這次沒有切換",
                makePendingConditions(.missing, attemptedSteps: [.switchPrimary]),
                .block(.switchNotCompleted(.switchAborted))
            ),
        ]
    }

    /// 已經切換，共用資料庫也可以使用
    var switchedSituations: [LaunchSituation] {
        [
            LaunchSituation("已經切換並退役", makeSharedConditions(makeSwitchedStatus()), .enter),
            LaunchSituation(
                "已經切換，沒有退役的紀錄",
                makeSharedConditions(makeSwitchedStatus(), state: makeUnretiredState()),
                .perform(.retireLegacyStore)
            ),
            LaunchSituation(
                "已經切換，退役的紀錄早於這次切換",
                makeSharedConditions(
                    makeSwitchedStatus(),
                    state: makeSharedState(retiredAt: 1_999)
                ),
                .perform(.retireLegacyStore)
            ),
            LaunchSituation(
                "已經切換，退役的紀錄早於改回以 SwiftData 為主的時間",
                makeSharedConditions(
                    makeSwitchedStatus(),
                    state: makeSharedState(retiredAt: 2_000, landedAt: 2_500)
                ),
                .perform(.retireLegacyStore)
            ),
            LaunchSituation(
                "已經切換，退役之後兩邊又比對相同過",
                makeSharedConditions(
                    makeStatus(switchedAt: 2_000, retirement: retirement, lastMatchedAt: 2_001)
                ),
                .perform(.retireLegacyStore)
            ),
            LaunchSituation(
                "已經切換，沒有退役的紀錄，裝置上也沒有 SwiftData",
                makeSharedConditions(
                    makeStatus(switchedAt: 2_000),
                    state: makeUnretiredState(),
                    legacyStore: .missing
                ),
                .enter
            ),
            LaunchSituation(
                "已經切換，退役的紀錄寫不進狀態檔",
                makeSharedConditions(
                    makeSwitchedStatus(),
                    state: makeUnretiredState(),
                    attemptedSteps: [.retireLegacyStore]
                ),
                .block(.retirementNotRecorded)
            ),
            LaunchSituation(
                "已經切換，共用資料庫沒有切換的時間",
                makeSharedConditions(makeStatus(retirement: retirement)),
                .perform(.repairSwitchRecord)
            ),
            LaunchSituation(
                "已經切換，共用資料庫記著較早的時間",
                makeSharedConditions(makeStatus(switchedAt: 1_999, retirement: retirement)),
                .perform(.repairSwitchRecord)
            ),
            LaunchSituation(
                "已經切換，共用資料庫沒有退役的紀錄",
                makeSharedConditions(makeStatus(switchedAt: 2_000)),
                .perform(.repairSwitchRecord)
            ),
            LaunchSituation(
                "已經切換，有沒做完的寫回",
                makeSharedConditions(
                    makeStatus(
                        switchedAt: 2_000,
                        retirement: retirement,
                        unfinishedLanding: SharedLedgerStatus.UnfinishedLanding(
                            backupName: "landing-1"
                        )
                    )
                ),
                .perform(.repairSwitchRecord)
            ),
            LaunchSituation(
                "已經切換，還留著寫回的序號",
                makeSharedConditions(makeSwitchedStatus(), hasWriteBackRecord: true),
                .perform(.repairSwitchRecord)
            ),
            LaunchSituation(
                "已經切換而沒有 SwiftData，還留著寫回的序號",
                makeSharedConditions(
                    makeStatus(switchedAt: 2_000),
                    state: makeUnretiredState(),
                    legacyStore: .missing,
                    hasWriteBackRecord: true
                ),
                .enter
            ),
            LaunchSituation(
                "已經切換，切換與退役補寫不進共用資料庫",
                makeSharedConditions(attemptedSteps: [.repairSwitchRecord]),
                .enter
            ),
            LaunchSituation(
                "已經切換，共用資料庫沒有訂單",
                makeSharedConditions(
                    makeStatus(switchedAt: 2_000, orderCount: 0, retirement: retirement)
                ),
                .enter
            ),
            LaunchSituation(
                "新安裝時就以共用資料庫為主，沒有退役的紀錄",
                makeSharedConditions(
                    makeStatus(
                        importCompletedAt: nil,
                        switchedAt: 2_000,
                        orderCount: 0,
                        legacyStoreAbsentAt: 2_000
                    ),
                    state: makeUnretiredState()
                ),
                .enter
            ),
            LaunchSituation(
                "退役之後以空白帳本開始，退役的時間早於這次切換",
                makeSharedConditions(
                    makeStatus(
                        importCompletedAt: nil,
                        switchedAt: 2_000,
                        orderCount: 0,
                        retirement: earlierRetirement,
                        startedEmptyAt: 2_000
                    ),
                    state: makeSharedState(retiredAt: 1_500)
                ),
                .enter
            ),
            LaunchSituation(
                "已經切換，開啟共用資料庫時連續終止，使用者重試",
                LaunchConditions(
                    stateAccess: .established(makeSwitchedState()),
                    isLedgerSuspended: true,
                    allowances: LaunchResolution.retry.allowances
                ),
                .perform(.openLedger)
            ),
        ]
    }

    /// 狀態檔讀不到或寫不進去時的出口
    var stateFileExits: [LaunchSituation.Exit] {
        [
            LaunchSituation.Exit(
                "寫不出狀態檔",
                LaunchConditions(
                    stateAccess: .notEstablished,
                    ledgerAccess: .missing,
                    attemptedSteps: [.openLedger, .establishState]
                ),
                .block(.stateFileUnwritable),
                retry: retrying(LaunchConditions(stateAccess: .notEstablished)),
                .perform(.openLedger)
            ),
            LaunchSituation.Exit(
                "狀態檔讀不到",
                LaunchConditions(stateAccess: .unreadable, ledgerAccess: .missing),
                .block(.stateFileUnreadable(canRebuildFromLedger: false)),
                resolutions: [.retry, .continueWithLocalData],
                retry: retrying(LaunchConditions(stateAccess: .unreadable)),
                .perform(.openLedger)
            ),
            LaunchSituation.Exit(
                "已經切換而退役的紀錄寫不進狀態檔",
                makeSharedConditions(
                    makeSwitchedStatus(),
                    state: makeUnretiredState(),
                    attemptedSteps: [.retireLegacyStore]
                ),
                .block(.retirementNotRecorded),
                retry: retrying(
                    makeSharedConditions(makeSwitchedStatus(), state: makeUnretiredState())
                ),
                .perform(.retireLegacyStore)
            ),
        ]
    }

    /// 開啟共用資料庫連續讓 App 終止，或移開沒有做完時的出口
    var suspendedExits: [LaunchSituation.Exit] {
        [
            LaunchSituation.Exit(
                "連續終止後重試，先計算 SwiftData 的訂單",
                makeSuspendedConditions(
                    legacyOrders: .counted(1),
                    attemptedSteps: [.protectLedger]
                ),
                .block(.openingInterrupted(canMoveAside: false)),
                retry: retrying(makeSuspendedConditions()),
                .perform(.countLegacyOrders)
            ),
            LaunchSituation.Exit(
                "連續終止後重試，SwiftData 有訂單就不開啟舊檔移開",
                makeSuspendedConditions(
                    legacyOrders: .counted(1),
                    attemptedSteps: [.protectLedger]
                ),
                .block(.openingInterrupted(canMoveAside: false)),
                retry: retrying(makeSuspendedConditions(legacyOrders: .counted(1))),
                .perform(.moveAsideWithoutOpening)
            ),
            LaunchSituation.Exit(
                "連續終止後重試，SwiftData 沒有訂單就開啟一次，也可以改為移開",
                makeSuspendedConditions(
                    legacyOrders: .counted(0),
                    attemptedSteps: [.protectLedger]
                ),
                .block(.openingInterrupted(canMoveAside: true)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(makeSuspendedConditions(legacyOrders: .counted(0))),
                .perform(.openLedger)
            ),
            LaunchSituation.Exit(
                "連續終止後重試，讀不到訂單筆數就開啟一次，也可以改為移開",
                makeSuspendedConditions(
                    legacyOrders: .unreadable,
                    attemptedSteps: [.protectLedger]
                ),
                .block(.openingInterrupted(canMoveAside: true)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(makeSuspendedConditions(legacyOrders: .unreadable)),
                .perform(.openLedger)
            ),
            LaunchSituation.Exit(
                "移開沒有做完",
                makePendingConditions(
                    .notOpened,
                    state: makeState(movingAsideTo: "backup"),
                    attemptedSteps: [.moveAside]
                ),
                .block(.moveAsideUnfinished),
                retry: retrying(
                    makePendingConditions(.notOpened, state: makeState(movingAsideTo: "backup"))
                ),
                .perform(.moveAside)
            ),
        ]
    }

    /// 要使用共用資料庫而它不能使用時的出口
    var sharedStoreExits: [LaunchSituation.Exit] {
        [
            LaunchSituation.Exit(
                "找不到共用資料庫",
                LaunchConditions(
                    stateAccess: .established(makeSwitchedState()),
                    ledgerAccess: .missing
                ),
                .block(.sharedUnavailable(.fileMissing)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(LaunchConditions(stateAccess: .established(makeSwitchedState()))),
                .perform(.openLedger)
            ),
            LaunchSituation.Exit(
                "已經切換，開啟共用資料庫時連續終止",
                LaunchConditions(
                    stateAccess: .established(makeSwitchedState()),
                    isLedgerSuspended: true
                ),
                .block(.sharedUnavailable(.repeatedInterruptions)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(
                    LaunchConditions(
                        stateAccess: .established(makeSwitchedState()),
                        isLedgerSuspended: true
                    )
                ),
                .perform(.openLedger)
            ),
            LaunchSituation.Exit(
                "新安裝建立不出共用資料庫",
                makeInstallationConditions(.missing, attemptedSteps: [.createLedger]),
                .block(.sharedUnavailable(.notCreated)),
                retry: retrying(makeInstallationConditions(.missing)),
                .perform(.createLedger)
            ),
            LaunchSituation.Exit(
                "SwiftData 已經退役",
                makeRetiredConditions(.missing),
                .block(.legacyStoreRetired),
                resolutions: [.startEmpty, .importRetiredStore],
                retry: retrying(makeRetiredConditions(.missing)),
                .block(.legacyStoreRetired)
            ),
        ]
    }

    /// 還沒切換而不能匯入或切換時的出口
    var switchExits: [LaunchSituation.Exit] {
        [
            LaunchSituation.Exit(
                "SwiftData 打不開",
                LaunchConditions(stateAccess: .established(makeState()), legacyStore: .unopenable),
                .requireLegacyStoreRecovery,
                resolutions: [],
                retry: retrying(
                    LaunchConditions(
                        stateAccess: .established(makeState()),
                        legacyStore: .unopenable
                    )
                ),
                .requireLegacyStoreRecovery
            ),
            LaunchSituation.Exit(
                "共用資料庫打不開而保留的份數到了上限",
                makePendingConditions(
                    .unopenable,
                    legacyOrders: .counted(1),
                    canMoveAsideAutomatically: false
                ),
                .block(.switchNotCompleted(.tooManyMovedAsideCopies)),
                retry: retrying(
                    makePendingConditions(
                        .unopenable,
                        legacyOrders: .counted(1),
                        canMoveAsideAutomatically: false
                    )
                ),
                .perform(.moveAside)
            ),
            LaunchSituation.Exit(
                "移開之後仍然打不開",
                makePendingConditions(
                    .unopenable,
                    legacyOrders: .counted(1),
                    attemptedSteps: [.moveAside]
                ),
                .block(.switchNotCompleted(.sharedLedgerUnreadable)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(makePendingConditions(.unopenable, legacyOrders: .counted(1))),
                .perform(.moveAside)
            ),
            LaunchSituation.Exit(
                "共用資料庫打不開而 SwiftData 沒有訂單",
                makePendingConditions(.unopenable, legacyOrders: .counted(0)),
                .block(.switchNotCompleted(.sharedLedgerUnreadable)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(makePendingConditions(.notOpened)),
                .perform(.openLedger)
            ),
            makeAbortedExit(.switchAborted),
            makeAbortedExit(.insufficientSpace),
            makeAbortedExit(
                .sharedLedgerUnreadable,
                resolutions: [.retry, .moveSharedLedgerAside]
            ),
            makeAbortedExit(.sharedLedgerIsPrimary, resolutions: [.retry, .moveSharedLedgerAside]),
            makeAbortedExit(.backupFailed, resolutions: [.retry, .recoverLegacyStore]),
            LaunchSituation.Exit(
                "匯入連續失敗三次",
                makePendingConditions(.readable(makeStatus(orderCount: 0, importFailureCount: 3))),
                .block(.switchNotCompleted(.repeatedFailures)),
                retry: retrying(
                    makePendingConditions(
                        .readable(makeStatus(orderCount: 0, importFailureCount: 3))
                    )
                ),
                .perform(.switchPrimary)
            ),
            LaunchSituation.Exit(
                "匯入連續中斷五次",
                makePendingConditions(.missing, state: makeState(unfinishedImportCount: 5)),
                .block(.switchNotCompleted(.repeatedInterruptions)),
                retry: retrying(
                    makePendingConditions(.missing, state: makeState(unfinishedImportCount: 5))
                ),
                .perform(.switchPrimary)
            ),
            LaunchSituation.Exit(
                "切換前毀損而保留的份數到了上限",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .counted(1),
                    canMoveAsideAutomatically: false
                ),
                .block(.switchNotCompleted(.tooManyMovedAsideCopies)),
                retry: retrying(
                    makePendingConditions(
                        .readable(makeStatus()),
                        ledgerIntegrity: .damaged,
                        legacyOrders: .counted(1),
                        canMoveAsideAutomatically: false
                    )
                ),
                .perform(.moveAside)
            ),
            LaunchSituation.Exit(
                "切換前毀損而讀不到 SwiftData 的訂單筆數，重試再算一次",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .damaged,
                    legacyOrders: .unreadable
                ),
                .block(.switchNotCompleted(.legacyStoreUnavailable)),
                resolutions: [.retry, .recoverLegacyStore],
                retry: retrying(
                    makePendingConditions(.readable(makeStatus()), ledgerIntegrity: .damaged)
                ),
                .perform(.countLegacyOrders)
            ),
            LaunchSituation.Exit(
                "切換前沒有檢查完，重試再檢查一次",
                makePendingConditions(
                    .readable(makeStatus()),
                    ledgerIntegrity: .notCompleted,
                    legacyOrders: .counted(1)
                ),
                .block(.switchNotCompleted(.sharedLedgerUnreadable)),
                resolutions: [.retry, .moveSharedLedgerAside],
                retry: retrying(
                    makePendingConditions(
                        .readable(makeStatus()),
                        ledgerIntegrity: .unchecked,
                        legacyOrders: .counted(1)
                    )
                ),
                .perform(.checkLedger)
            ),
        ]
    }

    /// 建立開啟共用資料庫連續讓 App 終止之後看到的狀況
    ///
    /// - Parameters:
    ///   - legacyOrders: SwiftData 的訂單筆數
    ///   - attemptedSteps: 這次判斷做過的步驟
    /// - Returns: 啟動時的狀況
    func makeSuspendedConditions(
        legacyOrders: LaunchConditions.LegacyOrderCount = .notCounted,
        attemptedSteps: Set<LaunchStep> = []
    ) -> LaunchConditions {
        LaunchConditions(
            stateAccess: .established(makeState()),
            legacyStore: .opened,
            isLedgerSuspended: true,
            legacyOrders: legacyOrders,
            attemptedSteps: legacyOrders == .notCounted
                ? attemptedSteps
                : attemptedSteps.union([.countLegacyOrders])
        )
    }

    /// 改成使用者要求重試的狀況
    ///
    /// - Parameter conditions: 原本的狀況
    /// - Returns: 重試時的狀況
    func retrying(_ conditions: LaunchConditions) -> LaunchConditions {
        var retryConditions = conditions
        retryConditions.allowances = LaunchResolution.retry.allowances
        return retryConditions
    }

    /// 建立切換沒有通過而中止的出口
    ///
    /// - Parameters:
    ///   - reason: 切換中止的原因
    ///   - resolutions: 預期可以選的動作
    /// - Returns: 帶著這個原因阻擋，重試時再切換一次
    func makeAbortedExit(
        _ reason: MigrationAttentionReason,
        resolutions: [LaunchResolution] = [.retry]
    ) -> LaunchSituation.Exit {
        var conditions = makePendingConditions(.missing, attemptedSteps: [.switchPrimary])
        conditions.switchOutcome = .aborted(reason)
        return LaunchSituation.Exit(
            "切換中止，原因 \(reason)",
            conditions,
            .block(.switchNotCompleted(reason)),
            resolutions: resolutions,
            retry: retrying(makePendingConditions(.missing)),
            .perform(.switchPrimary)
        )
    }

    /// 建立以 SwiftData 為主的狀態檔
    ///
    /// - Parameters:
    ///   - directoryName: 沒有做完的移開目標，沒有時為 `nil`
    ///   - landedAt: 改回以 SwiftData 為主的時間，沒有改回過時為 `nil`
    ///   - unfinishedImportCount: 匯入與切換沒有結束的次數
    /// - Returns: 狀態檔的內容
    func makeState(
        movingAsideTo directoryName: String? = nil,
        landedAt: Int64? = nil,
        unfinishedImportCount: Int = 0
    ) -> MigrationState {
        MigrationState(
            primaryStore: .swiftData,
            writerBuild: "424",
            hasUnlandedSharedData: false,
            pendingMoveAsideDirectoryName: directoryName,
            landedAt: landedAt.map { EpochMilliseconds($0) },
            unfinishedImportCount: unfinishedImportCount
        )
    }

    /// 建立在 2000 退役、之後共用資料庫不再是主要來源的狀態檔
    ///
    /// - Parameters:
    ///   - directoryName: 沒有做完的移開目標，沒有時為 `nil`
    ///   - landedAt: 改回以 SwiftData 為主的時間，沒有改回過時為 `nil`
    /// - Returns: 狀態檔的內容
    func makeRetiredState(
        movingAsideTo directoryName: String? = nil,
        landedAt: Int64? = nil
    ) -> MigrationState {
        var state = makeState(movingAsideTo: directoryName, landedAt: landedAt)
        state.retirement = retirement
        return state
    }

    /// 建立在 2000 切換、以共用資料庫為主的狀態檔
    ///
    /// - Parameters:
    ///   - retiredAt: 退役的時間，沒有退役的紀錄時為 `nil`
    ///   - landedAt: 改回以 SwiftData 為主的時間，沒有改回過時為 `nil`
    /// - Returns: 狀態檔的內容
    func makeSharedState(retiredAt: Int64?, landedAt: Int64? = nil) -> MigrationState {
        MigrationState(
            primaryStore: .shared,
            writerBuild: "430",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(2_000),
            landedAt: landedAt.map { EpochMilliseconds($0) },
            retirement: retiredAt.map { time in
                LegacyStoreRetirement(
                    stoppedAt: EpochMilliseconds(time),
                    dataThrough: EpochMilliseconds(time)
                )
            }
        )
    }

    /// 建立以共用資料庫為主、已經退役的狀態檔
    ///
    /// - Returns: 切換與退役都在 2000 的狀態檔
    func makeSwitchedState() -> MigrationState {
        makeSharedState(retiredAt: 2_000)
    }

    /// 建立之前的版本切換之後留下的狀態檔
    ///
    /// - Returns: 沒有退役紀錄的狀態檔
    func makeUnretiredState() -> MigrationState {
        makeSharedState(retiredAt: nil)
    }

    /// 建立和 `makeSwitchedState()` 相同的切換與退役
    ///
    /// - Returns: 切換與退役都在 2000 的遷移狀態
    func makeSwitchedStatus() -> SharedLedgerStatus {
        makeStatus(switchedAt: 2_000, retirement: retirement)
    }

    /// 建立共用資料庫的遷移狀態
    ///
    /// - Parameters:
    ///   - importCompletedAt: 匯入完成的時間
    ///   - switchedAt: 改用共用資料庫為主的時間
    ///   - landedAt: 改回以 SwiftData 為主的時間
    ///   - orderCount: 訂單筆數
    ///   - importFailureCount: 匯入連續失敗的次數
    ///   - retirement: SwiftData 退役的紀錄
    ///   - lastMatchedAt: 兩邊上次相同的時間，沒有指定時是匯入完成的時間
    ///   - unfinishedLanding: 沒有完成的寫回
    ///   - legacyStoreAbsentAt: 新安裝確認沒有 SwiftData 的時間
    ///   - startedEmptyAt: 使用者選擇以空白帳本開始的時間
    /// - Returns: 遷移狀態
    func makeStatus(
        importCompletedAt: Int64? = 1_000,
        switchedAt: Int64? = nil,
        landedAt: Int64? = nil,
        orderCount: Int = 3,
        importFailureCount: Int = 0,
        retirement: LegacyStoreRetirement? = nil,
        lastMatchedAt: Int64? = nil,
        unfinishedLanding: SharedLedgerStatus.UnfinishedLanding? = nil,
        legacyStoreAbsentAt: Int64? = nil,
        startedEmptyAt: Int64? = nil
    ) -> SharedLedgerStatus {
        SharedLedgerStatus(
            importCompletedAt: importCompletedAt.map { EpochMilliseconds($0) },
            lastImportOutcome: nil,
            consecutiveImportFailures: importFailureCount,
            switchedAt: switchedAt.map { EpochMilliseconds($0) },
            landedAt: landedAt.map { EpochMilliseconds($0) },
            recordCounts: [.order: orderCount],
            issues: [],
            retirement: retirement,
            lastMatchedAt: (lastMatchedAt ?? importCompletedAt).map { EpochMilliseconds($0) },
            unfinishedLanding: unfinishedLanding,
            legacyStoreAbsentAt: legacyStoreAbsentAt.map { EpochMilliseconds($0) },
            startedEmptyAt: startedEmptyAt.map { EpochMilliseconds($0) }
        )
    }

    /// 建立已經開啟 SwiftData，等著匯入與切換的狀況
    ///
    /// - Parameters:
    ///   - ledgerAccess: 共用資料庫的開啟與讀取結果
    ///   - state: 狀態檔的內容
    ///   - ledgerIntegrity: 共用資料庫檔案的檢查結果
    ///   - legacyOrders: SwiftData 的訂單筆數
    ///   - attemptedSteps: 這次判斷做過的步驟
    ///   - canMoveAsideAutomatically: 移開保留的份數是否還沒到上限
    /// - Returns: 啟動時的狀況
    func makePendingConditions(
        _ ledgerAccess: SharedLedgerAccess,
        state: MigrationState? = nil,
        ledgerIntegrity: LaunchConditions.LedgerIntegrity = .intact,
        legacyOrders: LaunchConditions.LegacyOrderCount = .notCounted,
        attemptedSteps: Set<LaunchStep> = [],
        canMoveAsideAutomatically: Bool = true
    ) -> LaunchConditions {
        LaunchConditions(
            stateAccess: .established(state ?? makeState()),
            legacyStore: .opened,
            ledgerAccess: ledgerAccess,
            canMoveAsideAutomatically: canMoveAsideAutomatically,
            ledgerIntegrity: ledgerIntegrity,
            legacyOrders: legacyOrders,
            attemptedSteps: legacyOrders == .notCounted
                ? attemptedSteps
                : attemptedSteps.union([.countLegacyOrders])
        )
    }

    /// 建立裝置上沒有 SwiftData，也沒有退役紀錄的狀況
    ///
    /// - Parameters:
    ///   - ledgerAccess: 共用資料庫的開啟與讀取結果
    ///   - isLedgerSuspended: 之前是否連續在開啟共用資料庫時終止
    ///   - ledgerIntegrity: 共用資料庫檔案的檢查結果
    ///   - attemptedSteps: 這次判斷做過的步驟
    /// - Returns: 啟動時的狀況
    func makeInstallationConditions(
        _ ledgerAccess: SharedLedgerAccess,
        isLedgerSuspended: Bool = false,
        ledgerIntegrity: LaunchConditions.LedgerIntegrity = .intact,
        attemptedSteps: Set<LaunchStep> = []
    ) -> LaunchConditions {
        LaunchConditions(
            stateAccess: .established(makeState()),
            legacyStore: .missing,
            ledgerAccess: ledgerAccess,
            isLedgerSuspended: isLedgerSuspended,
            ledgerIntegrity: ledgerIntegrity,
            attemptedSteps: attemptedSteps
        )
    }

    /// 建立 SwiftData 已經退役，共用資料庫又不是主要來源的狀況
    ///
    /// - Parameters:
    ///   - ledgerAccess: 共用資料庫的開啟與讀取結果
    ///   - state: 狀態檔的內容
    ///   - legacyStore: SwiftData 資料庫的狀況
    ///   - isLedgerSuspended: 之前是否連續在開啟共用資料庫時終止
    /// - Returns: 啟動時的狀況
    func makeRetiredConditions(
        _ ledgerAccess: SharedLedgerAccess,
        state: MigrationState? = nil,
        legacyStore: LegacyStoreAccess = .notOpened,
        isLedgerSuspended: Bool = false
    ) -> LaunchConditions {
        LaunchConditions(
            stateAccess: .established(state ?? makeRetiredState()),
            legacyStore: legacyStore,
            ledgerAccess: ledgerAccess,
            isLedgerSuspended: isLedgerSuspended
        )
    }

    /// 建立以共用資料庫為主，也讀得出遷移狀態的狀況
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    ///   - legacyStore: SwiftData 資料庫的狀況
    ///   - ledgerIntegrity: 共用資料庫檔案的檢查結果
    ///   - attemptedSteps: 這次判斷做過的步驟
    ///   - hasWriteBackRecord: 是否還留著寫回的序號
    /// - Returns: 啟動時的狀況
    func makeSharedConditions(
        _ status: SharedLedgerStatus? = nil,
        state: MigrationState? = nil,
        legacyStore: LegacyStoreAccess = .notOpened,
        ledgerIntegrity: LaunchConditions.LedgerIntegrity = .intact,
        attemptedSteps: Set<LaunchStep> = [],
        hasWriteBackRecord: Bool = false
    ) -> LaunchConditions {
        LaunchConditions(
            stateAccess: .established(state ?? makeSwitchedState()),
            legacyStore: legacyStore,
            ledgerAccess: .readable(status ?? makeStatus()),
            hasWriteBackRecord: hasWriteBackRecord,
            ledgerIntegrity: ledgerIntegrity,
            attemptedSteps: attemptedSteps
        )
    }

    /// 建立共用資料庫為主卻不能使用的狀況
    ///
    /// - Parameters:
    ///   - description: 狀況的說明
    ///   - access: 共用資料庫的開啟結果
    ///   - cause: 預期顯示的原因
    /// - Returns: 狀況與預期的阻擋原因
    func makeUnavailableSituation(
        _ description: String,
        _ access: SharedLedgerAccess,
        cause: SharedUnavailableCause
    ) -> LaunchSituation {
        LaunchSituation(
            "共用資料庫為主，\(description)",
            LaunchConditions(stateAccess: .established(makeSwitchedState()), ledgerAccess: access),
            .block(.sharedUnavailable(cause))
        )
    }
}
