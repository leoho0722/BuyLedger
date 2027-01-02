//
//  LedgerFailureViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerFailureViewState` 的單元測試，涵蓋由共用狀態建立、失敗說明與確認的文字
@MainActor
struct LedgerFailureViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "啟動", record: { faults.append($0) })
    }

    // MARK: - Tests

    // spectra-scenario: persistence-failure-recovery / A damaged ledger
    /// 驗證共用模組的每一種原因都對映到自己的說明，處置依共用模組的順序列出
    @Test("每一種原因都有自己的說明與處置")
    func init_每一種原因_對映到說明與處置() {
        // Given
        let expected: [SharedData.LaunchFailureReason: LedgerFailureViewState] = [
            .UNREADABLE: .init(reason: .unreadable, actions: [.retry, .moveAside]),
            .NEWER_SCHEMA: .init(reason: .newerSchema, actions: [.moveAside]),
            .DAMAGED: .init(reason: .damaged, actions: [.retry, .moveAside]),
            .OPENING_INTERRUPTED: .init(
                reason: .openingInterrupted,
                actions: [.retry, .moveAside]
            ),
            .NOT_UPGRADED: .init(reason: .notUpgraded, actions: [.retry]),
            .MISSING: .init(reason: .missing, actions: [.startEmpty]),
            .NOT_CREATED: .init(reason: .notCreated, actions: [.retry]),
            .RECORD_NOT_WRITTEN: .init(reason: .unreadable, actions: [.retry]),
        ]

        for reason in SharedData.LaunchFailureReason.allCases {
            // When
            let viewState = makeViewState(makePrompt(.init(reason: reason)))

            // Then
            #expect(viewState == expected[reason])
        }
        #expect(Set(LedgerFailureViewState.Reason.allCases.map(\.title.key)).count == 7)
        #expect(Set(LedgerFailureViewState.Reason.allCases.map(\.message.key)).count == 7)
        #expect(faults.events.isEmpty)
    }

    /// 驗證處置的狀況都帶進畫面，代碼和共用模組的相同
    @Test("處置的狀況都帶進畫面")
    func init_處置沒有執行_帶入狀況() {
        // Given
        var problem = LedgerLaunchResult.LedgerProblem(reason: .DAMAGED)
        problem.hasUnfinishedMove = true
        problem.hasFailedResolution = true
        let prompt = makePrompt(
            problem,
            confirmationCode: "moveAside",
            hasFailedUnlock: true,
            resolvingCode: "moveAside"
        )

        // When
        let viewState = makeViewState(prompt, isScreenLockMissing: true)

        // Then
        #expect(
            viewState == LedgerFailureViewState(
                reason: .damaged,
                actions: [.retry, .moveAside],
                hasUnfinishedMove: true,
                hasFailedResolution: true,
                hasFailedUnlock: true,
                isScreenLockMissing: true,
                isResolving: true,
                isConfirming: true
            )
        )
        #expect(viewState.actions.map(\.code) == ["retry", "moveAside"])
    }

    /// 驗證讀不懂原因與處置時當成這次打不開，並記下欄位，不會說成毀損或不見
    @Test("讀不懂原因時當成這次打不開並記錄")
    func init_讀不懂說明_當成這次打不開並記錄() {
        // Given
        let prompt = LaunchPhase.NeedsResolution(
            details: SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: [makeOption("retry"), makeOption("unknown")],
                explanation: "不是說明",
                hasFailedResolution: false,
                offersMigrationStatus: false,
                hidesContentWhileLocked: false
            ),
            confirmation: nil,
            hasFailedUnlock: false,
            resolvingCode: nil,
            isMigrationStatusPresented: false
        )

        // When
        let viewState = makeViewState(prompt)

        // Then
        #expect(viewState == LedgerFailureViewState(reason: .unreadable, actions: [.retry]))
        #expect(faults.events == ["啟動的欄位讀不懂：explanation", "啟動的欄位讀不懂：resolutions"])
    }

    // spectra-scenario: persistence-failure-recovery / The directory could not be moved
    /// 驗證失敗說明依處置的狀況選擇：移開還沒做完時說明下次會接著做，執行期間不顯示
    ///
    /// - Parameter example: 處置的狀況與預期的說明
    @Test("失敗說明依處置的狀況選擇", arguments: FailureExample.all)
    func failureMessage_各種狀況_選擇對應的說明(example: FailureExample) {
        // When
        let message = example.viewState.failureMessage

        // Then
        #expect(message?.key == example.expectedKey)
    }

    // spectra-scenario: persistence-failure-recovery / The shared database file is missing
    /// 驗證帳本不見時只說明建立空白帳本，其他原因說明原本的檔案會留著
    ///
    /// - Parameter reason: 不能使用的原因
    @Test("確認的文字依有沒有帳本可以移開選擇", arguments: LedgerFailureViewState.Reason.allCases)
    func confirmation_每一種原因_說明會發生的事(reason: LedgerFailureViewState.Reason) {
        // Given
        let viewState = LedgerFailureViewState(reason: reason, actions: [])

        // When
        let keys = [
            viewState.confirmationTitle.key,
            viewState.confirmationMessage.key,
            viewState.confirmationActionTitle.key,
        ]

        // Then
        let expected = reason == .missing
            ? [
                "launch.block.label.confirmStartEmptyLedger",
                "launch.block.message.confirmStartEmptyLedger",
                "launch.block.button.startEmpty",
            ]
            : [
                "launch.block.label.confirmMoveAside",
                "launch.block.message.confirmMoveAsideThenEmpty",
                "launch.block.button.confirmMoveAside",
            ]
        #expect(keys == expected)
    }
}

// MARK: - Nested Types

extension LedgerFailureViewStateTests {

    /// 共用模組的啟動階段
    typealias LaunchPhase = SharedPresentation.session.LaunchPhase

    /// 處置的狀況與預期的失敗說明
    struct FailureExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的狀況
        static let all = [
            Self(name: "還沒選過", viewState: makeViewState { _ in }, expectedKey: nil),
            Self(
                name: "沒有做完",
                viewState: makeViewState { $0.hasFailedResolution = true },
                expectedKey: "launch.block.message.actionUnfinished"
            ),
            Self(
                name: "移開沒有做完而可以重試",
                viewState: makeViewState {
                    $0.hasFailedResolution = true
                    $0.hasUnfinishedMove = true
                },
                expectedKey: "launch.block.message.moveUnfinishedRetry"
            ),
            Self(
                name: "移開沒有做完而不能重試",
                viewState: makeViewState {
                    $0.actions = [.moveAside]
                    $0.hasFailedResolution = true
                    $0.hasUnfinishedMove = true
                },
                expectedKey: "launch.block.message.moveUnfinished"
            ),
            Self(
                name: "沒有通過驗證",
                viewState: makeViewState {
                    $0.hasFailedResolution = true
                    $0.hasFailedUnlock = true
                },
                expectedKey: "settings.preference.message.authenticationNotCompleted"
            ),
            Self(
                name: "沒有設定密碼",
                viewState: makeViewState {
                    $0.hasFailedUnlock = true
                    $0.isScreenLockMissing = true
                },
                expectedKey: "settings.preference.message.screenLockRequired"
            ),
            Self(
                name: "正在執行",
                viewState: makeViewState {
                    $0.hasFailedResolution = true
                    $0.isResolving = true
                },
                expectedKey: nil
            ),
        ]

        /// 顯示在測試結果裡的狀況名稱
        let name: String

        /// 畫面的值
        let viewState: LedgerFailureViewState

        /// 預期的說明，不顯示時為 `nil`
        let expectedKey: String?

        /// 顯示在測試結果裡的狀況名稱
        var testDescription: String {
            name
        }

        /// 由這次打不開的畫面調整成要驗證的狀況
        ///
        /// - Parameter adjust: 調整的內容
        /// - Returns: 調整後的值
        private static func makeViewState(
            _ adjust: (inout LedgerFailureViewState) -> Void
        ) -> LedgerFailureViewState {
            var viewState = LedgerFailureViewState(
                reason: .unreadable,
                actions: [.retry, .moveAside]
            )
            adjust(&viewState)
            return viewState
        }
    }
}

// MARK: - Private Method

private extension LedgerFailureViewStateTests {

    /// 以測試的讀取器建立畫面的值
    ///
    /// - Parameters:
    ///   - prompt: 共用模組的處置畫面
    ///   - isScreenLockMissing: 裝置是否沒有設定密碼
    /// - Returns: 畫面的值
    func makeViewState(
        _ prompt: LaunchPhase.NeedsResolution,
        isScreenLockMissing: Bool = false
    ) -> LedgerFailureViewState {
        LedgerFailureViewState(prompt, isScreenLockMissing: isScreenLockMissing, reader: reader)
    }

    /// 以啟動準備送出的內容建立處置畫面
    ///
    /// - Parameters:
    ///   - problem: 帳本不能使用的原因與處置的狀況
    ///   - confirmationCode: 正在確認的處置代碼
    ///   - hasFailedUnlock: 是否沒有通過驗證
    ///   - resolvingCode: 正在執行的處置代碼
    /// - Returns: 共用模組的處置畫面
    func makePrompt(
        _ problem: LedgerLaunchResult.LedgerProblem,
        confirmationCode: String? = nil,
        hasFailedUnlock: Bool = false,
        resolvingCode: String? = nil
    ) -> LaunchPhase.NeedsResolution {
        let readiness = LedgerLaunchResult.unusable(problem).sharedReadiness
        guard
            let details = readiness as? SharedCapabilities.LaunchReadiness.NeedsResolution
        else {
            preconditionFailure("不能使用的結果一定要由使用者決定")
        }

        return LaunchPhase.NeedsResolution(
            details: details,
            confirmation: confirmationCode.map(makeOption),
            hasFailedUnlock: hasFailedUnlock,
            resolvingCode: resolvingCode,
            isMigrationStatusPresented: false
        )
    }

    /// 建立要先確認的處置選項
    ///
    /// - Parameter code: 處置代碼
    /// - Returns: 處置選項
    func makeOption(_ code: String) -> SharedCapabilities.LaunchResolutionOption {
        SharedCapabilities.LaunchResolutionOption(
            code: code,
            needsConfirmation: true,
            needsUnlock: true
        )
    }
}
