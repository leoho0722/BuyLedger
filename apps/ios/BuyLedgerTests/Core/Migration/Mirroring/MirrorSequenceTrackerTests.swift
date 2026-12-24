//
//  MirrorSequenceTrackerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `MirrorSequenceTracker` 的單元測試
struct MirrorSequenceTrackerTests {

    /// 驗證四筆寫入與重做、取快照、結清、停止、終止的所有先後，每一步都符合規則
    ///
    /// - Parameter file: 一開始的序號檔內容，檔案不在時為 `nil`
    @Test(arguments: [nil, MigrationSequences(writeIntent: 0, secondaryApplied: 0)])
    func suspicion_走過所有先後與終止_每一步都符合規則(file: MigrationSequences?) {
        // Given
        let start = MirrorSequenceModel(file: file)
        var visited: Set<MirrorSequenceModel> = [start]
        var pending = [(model: start, steps: [MirrorSequenceModel.Step]())]
        var index = 0

        // When
        while index < pending.count {
            let (model, steps) = pending[index]
            index += 1
            for step in MirrorSequenceModel.Step.allCases {
                var result = model
                guard result.perform(step), visited.insert(result).inserted else {
                    continue
                }

                // Then
                if let violation = Self.violation(in: result) {
                    Issue.record("\(violation)：\(steps + [step])")
                    return
                }
                pending.append((result, steps + [step]))
            }
        }
        #expect(visited.count > 10_000)
    }

    /// 驗證還原時，序號檔不在或兩個序號不相等都視為有寫入沒有重做
    ///
    /// - Parameter stored: 序號檔的內容，檔案不在時為 `nil`
    @Test(arguments: [nil, MigrationSequences(writeIntent: 9, secondaryApplied: 4)])
    func init_不能確定兩邊相同_視為有缺口(stored: MigrationSequences?) {
        // When
        let tracker = MirrorSequenceTracker(restoring: stored)

        // Then
        #expect(tracker.suspicion == .lostWrites)
        #expect(tracker.persistableApplied == nil)
    }
}

// MARK: - Private Method

private extension MirrorSequenceTrackerTests {

    /// 檢查一個狀態有沒有違反規則
    ///
    /// - Parameter model: 要檢查的狀態
    /// - Returns: 違反的規則，沒有時為 `nil`
    static func violation(in model: MirrorSequenceModel) -> String? {
        if model.isDifferent && model.suspicionAfterTermination == nil {
            return "內容不同，終止後卻看不出來"
        }

        let suspicions = [model.suspicion, model.suspicionAfterTermination]
        if !model.genuineDifferences.isEmpty && suspicions != [.difference, .difference] {
            return "語意不符沒有留下紀錄"
        }
        if model.genuineDifferences.isEmpty && suspicions.contains(.difference) {
            return "遺失造成的不同被算成語意不符"
        }
        if model.isIdle && model.lostWrites.isEmpty && model.genuineDifferences.isEmpty
            && suspicions != [nil, nil]
        {
            return "沒有遺失也沒有不同，卻要求比對"
        }
        return nil
    }
}
