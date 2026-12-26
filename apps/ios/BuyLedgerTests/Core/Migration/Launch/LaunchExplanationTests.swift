//
//  LaunchExplanationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LaunchExplanation` 的單元測試，涵蓋交給共用模組保管的文字，以及使用者可以選的事
struct LaunchExplanationTests {

    /// 驗證每一種阻擋原因轉成文字再還原後內容相同，畫面才能顯示原本的說明
    ///
    /// - Parameter reason: 阻擋的原因
    @Test("每一種阻擋原因的文字都能還原", arguments: LaunchBlockReason.testCases)
    func text_每一種阻擋原因_還原後內容相同(reason: LaunchBlockReason) {
        // Given
        let explanation = LaunchExplanation(
            block: LaunchBlock(
                reason: reason,
                legacyOrderCount: 3,
                sharedOrderCount: nil,
                hasFailedResolution: true,
                isLegacyStoreAvailable: false
            ),
            recoveryFailureReason: "磁碟空間不足"
        )

        // When
        let restored = LaunchExplanation(text: explanation.text)

        // Then
        #expect(restored == explanation)
    }

    /// 驗證內容相同時文字相同，內容不同時文字也不同；共用模組以文字判斷畫面要不要換新
    @Test("內容相同時文字才相同")
    func text_相同與不同的內容_文字跟著相同與不同() {
        // Given
        let blocks = LaunchBlockReason.testCases.map { LaunchBlock(reason: $0) }

        // When
        let texts = blocks.map { LaunchExplanation(block: $0).text }
        let repeatedTexts = blocks.map { LaunchExplanation(block: $0).text }

        // Then
        #expect(texts == repeatedTexts)
        #expect(Set(texts).count == blocks.count)
    }

    /// 驗證沒有阻擋畫面、只能復原 SwiftData 時，文字也能還原
    @Test("只能復原 SwiftData 時的文字也能還原")
    func text_沒有阻擋畫面_還原後內容相同() {
        // Given
        let explanation = LaunchExplanation(block: nil, recoveryFailureReason: "disk is full")

        // When
        let restored = LaunchExplanation(text: explanation.text)

        // Then
        #expect(restored == explanation)
    }

    /// 驗證不是由說明產生的文字沒有結果
    ///
    /// - Parameter text: 不是說明的文字
    @Test("讀不懂的文字沒有結果", arguments: ["", "retry", "[]", #"{"block":{}}"#])
    func init_不是說明的文字_沒有結果(text: String) {
        // When
        let explanation = LaunchExplanation(text: text)

        // Then
        #expect(explanation == nil)
    }

    /// 驗證使用者可以選的事、是否說明上次沒有做完，以及狀態頁的入口
    ///
    /// - Parameter example: 說明與預期的內容
    @Test("依說明決定可以選的事與狀態頁入口", arguments: Example.allCases)
    func selections_各種說明_決定可以選的事與狀態頁入口(example: Example) {
        // Given
        let explanation = example.explanation

        // When
        let selections = explanation.selections

        // Then
        #expect(selections == example.selections)
        #expect(explanation.hasFailedResolution == example.hasFailedResolution)
        #expect(explanation.offersMigrationStatus == example.offersMigrationStatus)
    }
}

// MARK: - Nested Types

extension LaunchExplanationTests {

    /// 不能顯示主內容時的一種說明
    enum Example: CaseIterable, Sendable {

        /// 共用資料庫不能使用
        case sharedUnavailable

        /// 上次選的動作沒有做完
        case failedResolution

        /// 切換沒有完成
        case switchAborted

        /// 由較新的版本寫入，沒有可以做的事
        case newerState

        /// 兩個資料庫都打不開
        case neitherStoreAvailable

        /// 兩個資料庫都打不開，復原 SwiftData 失敗過
        case failedRecoveryFromBlock

        /// SwiftData 是主要來源卻打不開
        case legacyStoreUnavailable

        /// SwiftData 是主要來源卻打不開，復原失敗過
        case failedRecovery

        /// 要顯示的說明
        var explanation: LaunchExplanation {
            switch self {
            case .sharedUnavailable:
                LaunchExplanation(block: LaunchBlock(reason: .sharedUnavailable(.fileMissing)))

            case .failedResolution:
                LaunchExplanation(
                    block: LaunchBlock(
                        reason: .legacyStoreEmpty(canRestore: true),
                        hasFailedResolution: true
                    )
                )

            case .switchAborted:
                LaunchExplanation(block: LaunchBlock(reason: .switchAborted(.insufficientSpace)))

            case .newerState:
                LaunchExplanation(block: LaunchBlock(reason: .newerState))

            case .neitherStoreAvailable:
                LaunchExplanation(
                    block: LaunchBlock(
                        reason: .sharedUnavailable(.damaged),
                        isLegacyStoreAvailable: false
                    )
                )

            case .failedRecoveryFromBlock:
                LaunchExplanation(
                    block: LaunchBlock(
                        reason: .sharedUnavailable(.damaged),
                        isLegacyStoreAvailable: false
                    ),
                    recoveryFailureReason: "disk is full"
                )

            case .legacyStoreUnavailable:
                LaunchExplanation(block: nil)

            case .failedRecovery:
                LaunchExplanation(block: nil, recoveryFailureReason: "disk is full")
            }
        }

        /// 預期可以選的事
        var selections: [LaunchSelection] {
            switch self {
            case .sharedUnavailable:
                [.resolution(.retry), .resolution(.continueWithLegacyStore)]

            case .failedResolution:
                [.resolution(.restoreFromSharedStore), .resolution(.continueEmpty)]

            case .switchAborted:
                [.resolution(.retry)]

            case .newerState:
                []

            case .neitherStoreAvailable:
                [.resolution(.retry), .resolution(.recoverLegacyStore)]

            case .failedRecoveryFromBlock:
                [.resolution(.recoverLegacyStore), .recoveryCancellation]

            case .legacyStoreUnavailable, .failedRecovery:
                [.resolution(.recoverLegacyStore)]
            }
        }

        /// 預期是否說明上次沒有做完
        var hasFailedResolution: Bool {
            switch self {
            case .failedResolution, .failedRecoveryFromBlock, .failedRecovery:
                true

            case .sharedUnavailable, .switchAborted, .newerState, .neitherStoreAvailable,
                 .legacyStoreUnavailable:
                false
            }
        }

        /// 預期是否可以打開資料遷移狀態頁
        var offersMigrationStatus: Bool {
            self == .switchAborted
        }
    }
}
