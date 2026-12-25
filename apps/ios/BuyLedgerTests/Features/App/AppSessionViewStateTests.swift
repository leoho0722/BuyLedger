//
//  AppSessionViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `AppSessionViewState` 的單元測試，涵蓋啟動階段對映到哪一個畫面、鎖定狀態與寫入失敗的通知
@MainActor
struct AppSessionViewStateTests {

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

    /// 驗證不必由使用者決定的階段各自對映到固定的畫面
    ///
    /// - Parameter example: 共用模組的階段與預期的畫面
    @Test("準備中、可以使用與要求重新啟動對映到固定的畫面", arguments: PhaseExample.allCases)
    func init_不必決定的階段_對映到固定的畫面(example: PhaseExample) {
        // Given
        let state = makeState(phase: example.sharedPhase)

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.phase == example.expected)
        #expect(!viewState.isPresentingModal)
        #expect(faults.events.isEmpty)
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證鎖定時只有主內容會被鎖定畫面蓋住，阻擋畫面照常顯示；解鎖按鈕的名稱與失敗說明跟著鎖定狀態
    @Test("鎖定時蓋住主內容，不蓋住阻擋畫面")
    func init_鎖定中_只蓋住主內容() {
        // Given
        let lock = SharedPresentation.session.AppLockState(
            isEnabled: true,
            isLocked: true,
            isAuthenticating: true,
            hasFailedAuthentication: true,
            biometryKind: .FINGERPRINT
        )
        let block = LaunchBlock(reason: .sharedUnavailable(.fileMissing))

        // When
        let ready = AppSessionViewState(
            makeState(phase: LaunchPhase.DataAvailable.shared, lock: lock),
            reader: reader
        )
        let blocked = AppSessionViewState(
            makeState(phase: makePrompt(LaunchExplanation(block: block)), lock: lock),
            reader: reader
        )

        // Then
        #expect(ready.showsLockScreen)
        #expect(
            ready.lock == AppLockViewState(
                biometryKind: .touchID,
                isAuthenticating: true,
                hasFailedAuthentication: true
            )
        )
        #expect(!blocked.showsLockScreen)
        #expect(blocked.phase == .blocked(LaunchBlockViewState(block: block)))
    }

    /// 驗證裝置支援的生物辨識種類逐一對映
    ///
    /// - Parameter example: 共用模組的種類與預期的種類
    @Test("生物辨識種類逐一對映", arguments: BiometryExample.allCases)
    func init_生物辨識種類_逐一對映(example: BiometryExample) {
        // Given
        let state = SharedPresentation.session.AppLockState(
            isEnabled: true,
            isLocked: true,
            isAuthenticating: false,
            hasFailedAuthentication: false,
            biometryKind: example.sharedKind
        )

        // When
        let viewState = AppLockViewState(state)

        // Then
        #expect(viewState == AppLockViewState(biometryKind: example.expected))
    }

    /// 驗證舊資料的狀態逐一對映，還不知道時視為沒有舊資料
    ///
    /// - Parameter example: 共用模組的舊資料狀態與預期的狀態
    @Test("舊資料的狀態逐一對映，還不知道時視為沒有", arguments: LegacyDataExample.allCases)
    func init_舊資料狀態_逐一對映(example: LegacyDataExample) {
        // Given
        let state = makeState(
            phase: LaunchPhase.DataAvailable.shared,
            legacyData: example.sharedState
        )

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.legacyData == example.expectedState)
    }

    /// 驗證有畫面關閉後才失敗的寫入時要告知使用者，總數原樣交出，關閉通知時才能送回
    @Test("有還沒告知的寫入失敗時顯示通知並帶著總數")
    func init_有還沒告知的寫入失敗_顯示通知() {
        // Given
        let state = makeState(phase: LaunchPhase.DataAvailable.shared, lateFailureCount: 3)

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.showsLateFailureNotice)
        #expect(viewState.lateFailureCount == 3)
    }

    /// 驗證要由使用者決定時，依說明、詢問中的事與正在執行的處置，選擇阻擋畫面或失敗畫面
    ///
    /// - Parameter example: 共用模組的處置畫面與預期的畫面
    @Test(
        "處置畫面依說明、詢問中的事與正在執行的處置選擇阻擋或失敗畫面",
        arguments: PromptExample.allCases
    )
    func init_要由使用者決定_選擇阻擋或失敗畫面(example: PromptExample) {
        // Given
        let state = makeState(phase: makePrompt(example))

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.phase == example.expected)
        #expect(viewState.isPresentingModal == example.isPresentingModal)
        #expect(faults.events.isEmpty)
    }

    /// 驗證讀不懂說明時停在只能重試的阻擋畫面，並記下讀不懂的欄位，不會顯示主內容
    @Test("讀不懂說明時停在阻擋畫面並記錄")
    func init_讀不懂說明_停在阻擋畫面並記錄() {
        // Given
        let phase = LaunchPhase.NeedsResolution(
            details: SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: [],
                explanation: "不是說明",
                hasFailedResolution: false,
                offersMigrationStatus: false
            ),
            confirmation: nil,
            hasFailedUnlock: false,
            resolvingCode: nil,
            isMigrationStatusPresented: false
        )

        // When
        let viewState = AppSessionViewState(makeState(phase: phase), reader: reader)

        // Then
        #expect(
            viewState.phase == .blocked(
                LaunchBlockViewState(block: LaunchBlock(reason: .stateFileUnavailable))
            )
        )
        #expect(faults.events == ["啟動的欄位讀不懂：explanation"])
    }
}

// MARK: - Nested Types

extension AppSessionViewStateTests {

    /// 共用模組的啟動階段
    typealias LaunchPhase = SharedPresentation.session.LaunchPhase

    /// 不必由使用者決定的階段
    enum PhaseExample: CaseIterable, Sendable {

        /// 還在判斷
        case checking

        /// 正在更新資料
        case preparing

        /// 可以顯示主內容
        case dataAvailable

        /// 要重新啟動
        case relaunchRequired

        /// 共用模組的階段
        var sharedPhase: any LaunchPhase {
            switch self {
            case .checking:
                LaunchPhase.Preparing(isUpdatingData: false)

            case .preparing:
                LaunchPhase.Preparing(isUpdatingData: true)

            case .dataAvailable:
                LaunchPhase.DataAvailable.shared

            case .relaunchRequired:
                LaunchPhase.RelaunchRequired.shared
            }
        }

        /// 預期的畫面
        var expected: AppSessionViewState.Phase {
            switch self {
            case .checking:
                .checking

            case .preparing:
                .preparing

            case .dataAvailable:
                .ready

            case .relaunchRequired:
                .storeUnavailable(PersistenceFailureViewState(phase: .relaunchRequired))
            }
        }
    }

    /// 裝置支援的生物辨識種類
    enum BiometryExample: CaseIterable, Sendable {

        /// Face ID
        case faceID

        /// Touch ID
        case touchID

        /// 沒有生物辨識，或沒有設定
        case unavailable

        /// 共用模組的種類
        var sharedKind: SharedCapabilities.BiometryKind {
            switch self {
            case .faceID:
                .FACE

            case .touchID:
                .FINGERPRINT

            case .unavailable:
                .UNAVAILABLE
            }
        }

        /// 預期的種類
        var expected: BiometricAuthService.BiometryKind {
            switch self {
            case .faceID:
                .faceID

            case .touchID:
                .touchID

            case .unavailable:
                .unavailable
            }
        }
    }

    /// 裝置上 SwiftData 資料的狀態
    enum LegacyDataExample: CaseIterable, Sendable {

        /// 主內容還不能出現，不知道狀態
        case unknown

        /// 沒有舊資料
        case absent

        /// 還沒匯入
        case pendingImport

        /// 已經匯入
        case imported

        /// 共用模組的狀態
        var sharedState: SharedCapabilities.LegacyDataState? {
            switch self {
            case .unknown:
                nil

            case .absent:
                .ABSENT

            case .pendingImport:
                .PENDING_IMPORT

            case .imported:
                .IMPORTED
            }
        }

        /// 預期對映成的狀態
        var expectedState: LegacyDataState {
            switch self {
            case .unknown, .absent:
                .absent

            case .pendingImport:
                .pendingImport

            case .imported:
                .imported
            }
        }
    }

    /// 要由使用者決定時的一種狀況
    enum PromptExample: CaseIterable, Sendable {

        /// 共用資料庫不能使用，上次選的事沒有通過驗證
        case blocked

        /// 共用模組表示上次選的事沒有做完
        case failedResolution

        /// 正在詢問要不要以舊資料繼續
        case confirmingContinue

        /// 開著資料遷移狀態頁
        case migrationStatus

        /// 從阻擋畫面選了復原，正在詢問
        case confirmingRecovery

        /// 已經確認復原，正在搬移檔案
        case recovering

        /// 從阻擋畫面復原失敗
        case failedRecovery

        /// SwiftData 是主要來源卻打不開
        case legacyStoreUnavailable

        /// SwiftData 是主要來源卻打不開，復原失敗後又在詢問
        case confirmingRetriedRecovery

        /// 交給共用模組保管的說明
        var explanation: LaunchExplanation {
            switch self {
            case .blocked, .failedResolution, .confirmingContinue:
                LaunchExplanation(block: LaunchBlock(reason: .sharedUnavailable(.fileMissing)))

            case .migrationStatus:
                LaunchExplanation(block: LaunchBlock(reason: .switchAborted(.insufficientSpace)))

            case .confirmingRecovery, .recovering:
                LaunchExplanation(block: Self.unavailableBlock)

            case .failedRecovery:
                LaunchExplanation(
                    block: Self.unavailableBlock,
                    recoveryFailureReason: "disk is full"
                )

            case .legacyStoreUnavailable:
                LaunchExplanation(block: nil)

            case .confirmingRetriedRecovery:
                LaunchExplanation(block: nil, recoveryFailureReason: "disk is full")
            }
        }

        /// 正在詢問的處置代碼，沒有在詢問時為 `nil`
        var confirmationCode: String? {
            switch self {
            case .confirmingContinue:
                "continueWithLegacyStore"

            case .confirmingRecovery, .confirmingRetriedRecovery:
                "recoverLegacyStore"

            case .blocked, .failedResolution, .migrationStatus, .recovering, .failedRecovery,
                 .legacyStoreUnavailable:
                nil
            }
        }

        /// 預期的畫面
        var expected: AppSessionViewState.Phase {
            switch self {
            case .blocked:
                .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(reason: .sharedUnavailable(.fileMissing)),
                        hasFailedUnlock: true
                    )
                )

            case .failedResolution:
                .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(
                            reason: .sharedUnavailable(.fileMissing),
                            hasFailedResolution: true
                        )
                    )
                )

            case .confirmingContinue:
                .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(reason: .sharedUnavailable(.fileMissing)),
                        confirmation: .continueWithLegacyStore
                    )
                )

            case .migrationStatus:
                .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(reason: .switchAborted(.insufficientSpace)),
                        isMigrationStatusPresented: true
                    )
                )

            case .confirmingRecovery:
                .storeUnavailable(PersistenceFailureViewState(isConfirmingRecovery: true))

            case .recovering, .legacyStoreUnavailable:
                .storeUnavailable(PersistenceFailureViewState())

            case .failedRecovery:
                .storeUnavailable(
                    PersistenceFailureViewState(
                        recoveryFailureReason: "disk is full",
                        returnsToBlockOnCancel: true
                    )
                )

            case .confirmingRetriedRecovery:
                .storeUnavailable(
                    PersistenceFailureViewState(
                        recoveryFailureReason: "disk is full",
                        isConfirmingRecovery: true
                    )
                )
            }
        }

        /// 預期是否正在呈現確認視窗或狀態頁
        var isPresentingModal: Bool {
            switch self {
            case .confirmingContinue, .migrationStatus, .confirmingRecovery,
                 .confirmingRetriedRecovery:
                true

            case .blocked, .failedResolution, .recovering, .failedRecovery,
                 .legacyStoreUnavailable:
                false
            }
        }

        /// 兩個資料庫都打不開的阻擋畫面
        private static let unavailableBlock = LaunchBlock(
            reason: .sharedUnavailable(.damaged),
            isLegacyStoreAvailable: false
        )
    }
}

// MARK: - Private Method

private extension AppSessionViewStateTests {

    /// 建立共用模組的 App 狀態
    ///
    /// - Parameters:
    ///   - phase: 啟動階段
    ///   - lock: 鎖定狀態，預設沒有啟用 App 鎖定
    ///   - legacyData: 舊資料的狀態
    ///   - lateFailureCount: 畫面關閉後才失敗的寫入總數
    /// - Returns: 共用模組的 App 狀態
    func makeState(
        phase: any LaunchPhase,
        lock: SharedPresentation.session.AppLockState? = nil,
        legacyData: SharedCapabilities.LegacyDataState? = nil,
        lateFailureCount: Int64 = 0
    ) -> SharedPresentation.session.AppSessionState {
        SharedPresentation.session.AppSessionState(
            phase: phase,
            lock: lock ?? SharedPresentation.session.AppLockState(
                isEnabled: false,
                isLocked: false,
                isAuthenticating: false,
                hasFailedAuthentication: false,
                biometryKind: .FACE
            ),
            legacyData: legacyData,
            lateFailureCount: lateFailureCount
        )
    }

    /// 建立沒有在詢問的處置畫面
    ///
    /// - Parameter explanation: 交給共用模組保管的說明
    /// - Returns: 共用模組的處置畫面
    func makePrompt(_ explanation: LaunchExplanation) -> LaunchPhase.NeedsResolution {
        LaunchPhase.NeedsResolution(
            details: SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: [],
                explanation: explanation.text,
                hasFailedResolution: false,
                offersMigrationStatus: false
            ),
            confirmation: nil,
            hasFailedUnlock: false,
            resolvingCode: nil,
            isMigrationStatusPresented: false
        )
    }

    /// 建立一種狀況的處置畫面
    ///
    /// - Parameter example: 要由使用者決定的狀況
    /// - Returns: 共用模組的處置畫面
    func makePrompt(_ example: PromptExample) -> LaunchPhase.NeedsResolution {
        LaunchPhase.NeedsResolution(
            details: SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: [],
                explanation: example.explanation.text,
                hasFailedResolution: example == .failedResolution,
                offersMigrationStatus: example == .migrationStatus
            ),
            confirmation: example.confirmationCode.map {
                SharedCapabilities.LaunchResolutionOption(
                    code: $0,
                    needsConfirmation: true,
                    needsUnlock: false
                )
            },
            hasFailedUnlock: example == .blocked,
            resolvingCode: example == .recovering ? "recoverLegacyStore" : nil,
            isMigrationStatusPresented: example == .migrationStatus
        )
    }
}
