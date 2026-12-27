//
//  LaunchExplanationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LaunchExplanation` 的單元測試，涵蓋交給共用模組保管的文字，以及使用者可以選的動作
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
                legacyStore: .retired(dataThrough: EpochMilliseconds(2_000), isStored: true),
                sharedOrderCount: 3,
                hasFailedResolution: true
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

    /// 驗證使用者可以選的動作、哪些要先解鎖、是否說明上次沒有做完、狀態頁的入口，以及鎖定時要不要遮住內容
    ///
    /// - Parameter example: 說明與預期的內容
    @Test("依說明決定可以選的動作、狀態頁入口與鎖定時的顯示", arguments: Example.allCases)
    func resolutions_各種說明_決定可以選的動作與狀態頁入口(example: Example) {
        // Given
        let explanation = example.explanation

        // When
        let resolutions = explanation.resolutions
        let lockedResolutions = resolutions.filter(explanation.needsUnlock(for:))

        // Then
        #expect(resolutions == example.resolutions)
        #expect(lockedResolutions == example.lockedResolutions)
        #expect(explanation.hasFailedResolution == example.hasFailedResolution)
        #expect(explanation.offersMigrationStatus == example.offersMigrationStatus)
        #expect(explanation.hidesContentWhileLocked == example.hidesContentWhileLocked)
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

        /// SwiftData 已經退役，由使用者決定怎麼開始
        case legacyStoreRetired

        /// 讀不出 SwiftData 的內容而沒有切換
        case legacyStoreUnreadable

        /// 讀不出 SwiftData 的內容，復原它失敗過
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
                        legacyStore: .pending(orderCount: 0),
                        hasFailedResolution: true
                    )
                )

            case .switchAborted:
                LaunchExplanation(block: LaunchBlock(reason: .switchAborted(.insufficientSpace)))

            case .newerState:
                LaunchExplanation(block: LaunchBlock(reason: .newerState))

            case .legacyStoreRetired:
                LaunchExplanation(
                    block: LaunchBlock(
                        reason: .legacyStoreRetired,
                        legacyStore: .retired(
                            dataThrough: EpochMilliseconds(2_000),
                            isStored: true
                        )
                    )
                )

            case .legacyStoreUnreadable:
                LaunchExplanation(
                    block: LaunchBlock(reason: .switchAborted(.legacyStoreUnavailable))
                )

            case .failedRecoveryFromBlock:
                LaunchExplanation(
                    block: LaunchBlock(reason: .switchAborted(.legacyStoreUnavailable)),
                    recoveryFailureReason: "disk is full"
                )

            case .legacyStoreUnavailable:
                LaunchExplanation(block: nil)

            case .failedRecovery:
                LaunchExplanation(block: nil, recoveryFailureReason: "disk is full")
            }
        }

        /// 預期可以選的動作
        var resolutions: [LaunchResolution] {
            switch self {
            case .sharedUnavailable:
                [.retry, .moveSharedLedgerAside]

            case .failedResolution:
                [.restoreFromSharedStore, .moveSharedLedgerAside]

            case .switchAborted:
                [.retry]

            case .newerState:
                []

            case .legacyStoreRetired:
                [.startEmpty, .importRetiredStore]

            case .legacyStoreUnreadable, .failedRecoveryFromBlock:
                [.retry, .recoverLegacyStore]

            case .legacyStoreUnavailable, .failedRecovery:
                [.recoverLegacyStore]
            }
        }

        /// 預期要先解鎖才能執行的動作；SwiftData 打不開時沒有讀得到的內容，復原它不必解鎖
        var lockedResolutions: [LaunchResolution] {
            switch self {
            case .sharedUnavailable:
                [.moveSharedLedgerAside]

            case .failedResolution:
                [.restoreFromSharedStore, .moveSharedLedgerAside]

            case .legacyStoreRetired:
                [.startEmpty, .importRetiredStore]

            case .legacyStoreUnreadable, .failedRecoveryFromBlock:
                [.recoverLegacyStore]

            case .switchAborted, .newerState, .legacyStoreUnavailable, .failedRecovery:
                []
            }
        }

        /// 預期是否說明上次沒有做完
        var hasFailedResolution: Bool {
            switch self {
            case .failedResolution, .failedRecoveryFromBlock, .failedRecovery:
                true

            case .sharedUnavailable, .switchAborted, .newerState, .legacyStoreRetired,
                 .legacyStoreUnreadable, .legacyStoreUnavailable:
                false
            }
        }

        /// 預期是否可以打開資料遷移狀態頁
        var offersMigrationStatus: Bool {
            switch self {
            case .switchAborted, .legacyStoreUnreadable, .failedRecoveryFromBlock:
                true

            case .sharedUnavailable, .failedResolution, .newerState, .legacyStoreRetired,
                 .legacyStoreUnavailable, .failedRecovery:
                false
            }
        }

        /// 預期鎖定時是否要先解鎖才看得到內容
        var hidesContentWhileLocked: Bool {
            self == .legacyStoreRetired
        }
    }
}
