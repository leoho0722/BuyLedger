//
//  LaunchBlockReason+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

extension LaunchBlockReason {

    /// 每一種阻擋原因各一個例子，落地沒有完成的每一種次數與每一種沒有切換的原因也各一個
    static var testCases: [Self] {
        let failures: [LandingFailure] = [
            .interrupted,
            .notEqual,
            .photosMissing(orderIDs: ["A0005", "A0012"]),
            .failed,
        ]
        return [.newerState, .stateFileUnavailable]
            + [.insufficientSpace(requiredByteCount: 48_000_000)]
            + SharedUnavailableCause.allCases.map { .sharedUnavailable($0) }
            + failures.flatMap { failure in
                [1, 2, nil].map { .landingFailed(failure, attemptCount: $0) }
            }
            + [true, false].map { .legacyStoreEmpty(canRestore: $0) }
            + MigrationAttentionReason.allCases.map { .switchAborted($0) }
    }
}
