//
//  LaunchBlockReason+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

extension LaunchBlockReason {

    /// 每一種阻擋原因各一個例子，每一種沒有切換的原因也各一個
    static var testCases: [Self] {
        [.newerState, .stateFileUnwritable, .retirementNotRecorded, .moveAsideUnfinished]
            + [.legacyStoreRetired, .insufficientSpace(requiredByteCount: 48_000_000)]
            + [true, false].map { .stateFileUnreadable(canRebuildFromLedger: $0) }
            + SharedUnavailableCause.allCases.map { .sharedUnavailable($0) }
            + [true, false].map { .openingInterrupted(canMoveAside: $0) }
            + [true, false].map { .legacyStoreEmpty(canRestore: $0) }
            + MigrationAttentionReason.allCases.map { .switchNotCompleted($0) }
    }
}
