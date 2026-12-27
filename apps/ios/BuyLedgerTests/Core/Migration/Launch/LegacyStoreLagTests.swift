//
//  LegacyStoreLagTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LegacyStoreLag` 的單元測試
struct LegacyStoreLagTests {

    /// 驗證序號相等、沒有還沒比對的不同，也沒有做到一半的寫回時才確定 SwiftData 有全部的寫入
    ///
    /// - Parameters:
    ///   - sequences: 序號檔的內容
    ///   - isLandingUnfinished: 是否有沒有完成的寫回
    ///   - expected: 預期的原因，確定有全部的寫入時為 `nil`
    @Test(arguments: LegacyStoreLagTests.examples)
    func init_之前的版本留下的紀錄_依序判斷原因(
        sequences: MigrationSequences?,
        isLandingUnfinished: Bool,
        expected: LegacyStoreLag?
    ) {
        // When
        let lag = LegacyStoreLag(sequences: sequences, isLandingUnfinished: isLandingUnfinished)

        // Then
        #expect(lag == expected)
    }

    /// 驗證寫進問題紀錄的代碼維持不變，已經寫入的紀錄才讀得懂
    @Test
    func rawValue_每一種原因_是固定的代碼() {
        // When
        let codes = LegacyStoreLag.allCases.map(\.rawValue)

        // Then
        #expect(
            codes == [
                "sequenceMissing",
                "writeBackBehind",
                "unresolvedMismatch",
                "landingUnfinished",
                "notCompared",
            ]
        )
    }
}

// MARK: - Computed Properties

private extension LegacyStoreLagTests {

    /// 之前的版本留下的紀錄與預期的原因
    static var examples: [(MigrationSequences?, Bool, LegacyStoreLag?)] {
        let equal = MigrationSequences(writeIntent: 7, secondaryApplied: 7)
        let behind = MigrationSequences(writeIntent: 8, secondaryApplied: 7)
        let mismatched = MigrationSequences(
            writeIntent: 7,
            secondaryApplied: 7,
            unresolvedMismatch: 6
        )
        let countOnly = MigrationSequences(unfinishedLaunchCount: 1)
        return [
            (nil, false, .sequenceMissing),
            (countOnly, false, .sequenceMissing),
            (nil, true, .sequenceMissing),
            (behind, false, .writeBackBehind),
            (behind, true, .writeBackBehind),
            (mismatched, false, .unresolvedMismatch),
            (equal, true, .landingUnfinished),
            (equal, false, nil),
        ]
    }
}
