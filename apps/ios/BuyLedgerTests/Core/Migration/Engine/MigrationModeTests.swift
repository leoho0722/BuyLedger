//
//  MigrationModeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Testing

@testable import BuyLedger

/// `MigrationMode` 依兩個資料庫的紀錄決定模式的單元測試
struct MigrationModeTests {

    // MARK: - Properties

    /// 匯入已經完成的共用資料庫
    private static let completedLedger = makeLedgerAccess(isImportCompleted: true)

    /// 各種紀錄與預期的模式，前面的條件優先於後面的條件
    private static let modeCases: [ModeCase] = [
        ModeCase(
            stateAccess: .newerSchema(version: 2),
            ledgerAccess: completedLedger,
            expected: .needsAttention(.newerStateFile)
        ),
        ModeCase(
            stateAccess: .notEstablished,
            ledgerAccess: completedLedger,
            expected: .needsAttention(.stateFileUnavailable)
        ),
        ModeCase(
            stateAccess: .unreadable,
            ledgerAccess: completedLedger,
            expected: .needsAttention(.stateFileUnavailable)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.shared, pendingMoveAsideDirectoryName: "moved"),
            ledgerAccess: completedLedger,
            expected: .needsAttention(.sharedStoreIsPrimary)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, pendingMoveAsideDirectoryName: "moved"),
            ledgerAccess: completedLedger,
            expected: .needsAttention(.moveAsideUnfinished)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .missing,
            expected: .notImported
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .notOpened,
            expected: .needsAttention(.repeatedInterruptions)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: makeLedgerAccess(isImportCompleted: true, consecutiveFailures: 5),
            expected: .imported
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: makeLedgerAccess(consecutiveFailures: 3),
            expected: .needsAttention(.repeatedFailures)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: makeLedgerAccess(consecutiveFailures: 2),
            movedAsideCopyCount: 3,
            expected: .notImported
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, unfinishedImportCount: 4),
            ledgerAccess: .missing,
            expected: .notImported
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, unfinishedImportCount: 5),
            ledgerAccess: .missing,
            expected: .needsAttention(.repeatedInterruptions)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, unfinishedImportCount: 5),
            ledgerAccess: makeLedgerAccess(consecutiveFailures: 3),
            expected: .needsAttention(.repeatedFailures)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, unfinishedImportCount: 4),
            ledgerAccess: completedLedger,
            expected: .imported
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, unfinishedImportCount: 5),
            ledgerAccess: completedLedger,
            expected: .needsAttention(.repeatedInterruptions)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: makeLedgerAccess(isImportCompleted: true, isRebuildPending: true),
            expected: .notImported
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .unopenable,
            movedAsideCopyCount: 3,
            expected: .needsAttention(.tooManyMovedAsideCopies)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .unreadable,
            movedAsideCopyCount: 3,
            expected: .needsAttention(.tooManyMovedAsideCopies)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .newerSchema,
            movedAsideCopyCount: 3,
            expected: .needsAttention(.tooManyMovedAsideCopies)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .unopenable,
            movedAsideCopyCount: 2,
            expected: .needsAttention(.sharedDatabaseUnreadable)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .unreadable,
            movedAsideCopyCount: 2,
            expected: .needsAttention(.sharedDatabaseUnreadable)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.shared),
            ledgerAccess: completedLedger,
            buildPrimaryStore: .shared,
            expected: .sharedPrimary
        ),
        ModeCase(
            stateAccess: makeStateAccess(.shared),
            ledgerAccess: .unopenable,
            buildPrimaryStore: .shared,
            expected: .sharedPrimary
        ),
        ModeCase(
            stateAccess: makeStateAccess(.shared, unfinishedImportCount: 4),
            ledgerAccess: completedLedger,
            buildPrimaryStore: .shared,
            expected: .sharedPrimary
        ),
        ModeCase(
            stateAccess: makeStateAccess(.shared),
            ledgerAccess: makeLedgerAccess(
                isImportCompleted: true,
                orderIDsMissingPhotos: ["A0001"]
            ),
            buildPrimaryStore: .shared,
            expected: .needsAttention(.photosMissing)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.shared, unfinishedImportCount: 5),
            ledgerAccess: makeLedgerAccess(
                isImportCompleted: true,
                orderIDsMissingPhotos: ["A0001"]
            ),
            buildPrimaryStore: .shared,
            expected: .needsAttention(.repeatedInterruptions)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: completedLedger,
            buildPrimaryStore: .shared,
            expected: .needsAttention(.switchAborted)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: .missing,
            buildPrimaryStore: .shared,
            expected: .needsAttention(.switchAborted)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData, unfinishedImportCount: 5),
            ledgerAccess: completedLedger,
            buildPrimaryStore: .shared,
            expected: .needsAttention(.repeatedInterruptions)
        ),
        ModeCase(
            stateAccess: makeStateAccess(.swiftData),
            ledgerAccess: makeLedgerAccess(consecutiveFailures: 3),
            buildPrimaryStore: .shared,
            expected: .needsAttention(.repeatedFailures)
        ),
    ]

    /// 驗證依固定的優先順序決定模式
    ///
    /// - Parameter modeCase: 兩個資料庫的紀錄與預期的模式
    @Test(arguments: MigrationModeTests.modeCases)
    func init_兩個資料庫的紀錄_依優先順序決定模式(modeCase: ModeCase) {
        // Given
        let ledgerAccess = modeCase.ledgerAccess

        // When
        let mode = MigrationMode(
            stateAccess: modeCase.stateAccess,
            ledgerAccess: ledgerAccess,
            movedAsideCopyCount: modeCase.movedAsideCopyCount,
            buildPrimaryStore: modeCase.buildPrimaryStore
        )

        // Then
        #expect(mode == modeCase.expected)
    }
}

// MARK: - Nested Types

extension MigrationModeTests {

    /// 一組紀錄與預期的模式
    struct ModeCase: Sendable {

        /// 狀態檔的讀取結果
        let stateAccess: MigrationStateStore.Access

        /// 共用資料庫的開啟與讀取結果
        let ledgerAccess: SharedLedgerAccess

        /// 移開保留的共用資料庫有幾份
        var movedAsideCopyCount = 0

        /// 這個版本要以哪一個資料庫為主
        var buildPrimaryStore = MigrationPrimaryStore.swiftData

        /// 預期的模式
        let expected: MigrationMode
    }
}

// MARK: - Private Method

private extension MigrationModeTests {

    /// 組出已建立的狀態檔
    ///
    /// - Parameters:
    ///   - primaryStore: 主要來源
    ///   - pendingMoveAsideDirectoryName: 進行中的移開目錄
    ///   - unfinishedImportCount: 連續沒有結束的匯入次數
    /// - Returns: 狀態檔的讀取結果
    static func makeStateAccess(
        _ primaryStore: MigrationPrimaryStore,
        pendingMoveAsideDirectoryName: String? = nil,
        unfinishedImportCount: Int = 0
    ) -> MigrationStateStore.Access {
        .established(
            MigrationState(
                primaryStore: primaryStore,
                writerBuild: "200",
                hasUnlandedSharedData: false,
                pendingMoveAsideDirectoryName: pendingMoveAsideDirectoryName,
                unfinishedImportCount: unfinishedImportCount
            )
        )
    }

    /// 組出可以讀取的共用資料庫
    ///
    /// - Parameters:
    ///   - isImportCompleted: 是否已經匯入完成
    ///   - consecutiveFailures: 匯入連續失敗的次數
    ///   - isRebuildPending: 是否記下了還沒做的重建
    ///   - orderIDsMissingPhotos: 有照片在兩個資料庫都找不到的訂單編號
    /// - Returns: 共用資料庫的讀取結果
    static func makeLedgerAccess(
        isImportCompleted: Bool = false,
        consecutiveFailures: Int = 0,
        isRebuildPending: Bool = false,
        orderIDsMissingPhotos: [String] = []
    ) -> SharedLedgerAccess {
        .readable(
            SharedLedgerStatus(
                importCompletedAt: isImportCompleted ? EpochMilliseconds(1_000) : nil,
                lastImportOutcome: nil,
                consecutiveImportFailures: consecutiveFailures,
                switchedAt: nil,
                landedAt: nil,
                recordCounts: [:],
                issues: [],
                isRebuildPending: isRebuildPending,
                orderIDsMissingPhotos: orderIDsMissingPhotos
            )
        )
    }
}
