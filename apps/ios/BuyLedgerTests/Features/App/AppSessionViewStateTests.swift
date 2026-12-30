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
            isScreenLockMissing: false,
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

    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    /// 驗證裝置沒有設定密碼時鎖定畫面帶著原因；阻擋畫面只有上一次的動作沒有通過驗證才帶
    ///
    /// - Parameter hasFailedUnlock: 上一次選的動作是否沒有通過驗證
    @Test("裝置沒有設定密碼時帶著原因", arguments: [true, false])
    func init_裝置沒有設定密碼_帶著原因(hasFailedUnlock: Bool) {
        // Given
        let lock = SharedPresentation.session.AppLockState(
            isEnabled: true,
            isLocked: true,
            isAuthenticating: false,
            hasFailedAuthentication: true,
            isScreenLockMissing: true,
            biometryKind: .UNAVAILABLE
        )
        let block = LaunchBlock(reason: .sharedUnavailable(.fileMissing))
        let prompt = makePrompt(LaunchExplanation(block: block), hasFailedUnlock: hasFailedUnlock)

        // When
        let viewState = AppSessionViewState(makeState(phase: prompt, lock: lock), reader: reader)

        // Then
        #expect(
            viewState.lock == AppLockViewState(
                biometryKind: .unavailable,
                hasFailedAuthentication: true,
                isScreenLockMissing: true
            )
        )
        #expect(
            viewState.phase == .blocked(
                LaunchBlockViewState(
                    block: block,
                    hasFailedUnlock: hasFailedUnlock,
                    isScreenLockMissing: hasFailedUnlock
                )
            )
        )
    }

    // spectra-scenario: telemetry-transparency / The app lock comes before the question
    /// 驗證還沒選擇時請使用者選擇，選過就不再詢問，鎖定時先解鎖；三種選擇都對映成 App 的型別
    ///
    /// - Parameters:
    ///   - consent: 共用模組的選擇
    ///   - isLocked: 是否鎖住
    @Test(
        "只有還沒選擇而且沒有鎖住時才詢問",
        arguments: [TelemetryConsent.undecided, .granted, .denied], [true, false]
    )
    func init_各種收集紀錄的選擇_還沒選擇而且解鎖後才詢問(consent: TelemetryConsent, isLocked: Bool) {
        // Given
        let lock = SharedPresentation.session.AppLockState(
            isEnabled: isLocked,
            isLocked: isLocked,
            isAuthenticating: false,
            hasFailedAuthentication: false,
            isScreenLockMissing: false,
            biometryKind: .FACE
        )
        let state = makeState(
            phase: LaunchPhase.DataAvailable.shared,
            lock: lock,
            telemetryConsent: consent.shared
        )

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.telemetryConsent == consent)
        #expect(viewState.needsTelemetryConsent == (consent == .undecided && !isLocked))
        #expect(viewState.showsLockScreen == isLocked)
    }

    // spectra-scenario: primary-store-switch / The app lock comes first
    /// 驗證復原畫面會顯示資料截止的日期，鎖定時由鎖定畫面蓋住，解鎖後才看得到
    ///
    /// - Parameter isLocked: 是否鎖住
    @Test("復原畫面在鎖定時由鎖定畫面蓋住", arguments: [true, false])
    func init_復原畫面_鎖定時由鎖定畫面蓋住(isLocked: Bool) {
        // Given
        let lock = SharedPresentation.session.AppLockState(
            isEnabled: true,
            isLocked: isLocked,
            isAuthenticating: false,
            hasFailedAuthentication: false,
            isScreenLockMissing: false,
            biometryKind: .FACE
        )
        let explanation = LaunchExplanation(
            block: LaunchBlock(
                reason: .legacyStoreRetired,
                legacyStore: .retired(
                    dataThrough: EpochMilliseconds(1_803_924_000_000),
                    isStored: true
                )
            )
        )

        // When
        let viewState = AppSessionViewState(
            makeState(phase: makePrompt(explanation), lock: lock),
            reader: reader
        )

        // Then
        #expect(viewState.showsLockScreen == isLocked)
    }

    /// 驗證介面語言照共用模組的狀態，資料可以使用之前的畫面也一樣
    ///
    /// - Parameter language: 使用者選用的語言
    @Test("介面語言照共用模組的狀態", arguments: [AppLanguage.traditionalChinese, .english])
    func init_選用的語言_照共用模組的狀態(language: AppLanguage) {
        // Given
        let state = makeState(
            phase: LaunchPhase.Preparing(isUpdatingData: false),
            language: language.sharedLanguage
        )

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.language == language)
        #expect(!viewState.isDataAvailable)
    }

    /// 驗證裝置支援的生物辨識種類逐一對映
    ///
    /// - Parameter kind: 預期的種類
    @Test(
        "生物辨識種類逐一對映",
        arguments: [BiometricAuthService.BiometryKind.faceID, .touchID, .unavailable]
    )
    func init_生物辨識種類_逐一對映(kind: BiometricAuthService.BiometryKind) {
        // Given
        let state = SharedPresentation.session.AppLockState(
            isEnabled: true,
            isLocked: true,
            isAuthenticating: false,
            hasFailedAuthentication: false,
            isScreenLockMissing: false,
            biometryKind: kind.shared
        )

        // When
        let viewState = AppLockViewState(state)

        // Then
        #expect(viewState == AppLockViewState(biometryKind: kind))
    }

    /// 驗證舊資料的狀態逐一對映，還不知道時視為沒有舊資料
    ///
    /// - Parameter example: 共用模組的舊資料狀態與預期的狀態
    @Test("舊資料的狀態逐一對映，還不知道時視為沒有", arguments: LegacyDataExample.all)
    func init_舊資料狀態_逐一對映(example: LegacyDataExample) {
        // Given
        let state = makeState(
            phase: LaunchPhase.DataAvailable.shared,
            legacyData: example.legacyData?.sharedState
        )

        // When
        let viewState = AppSessionViewState(state, reader: reader)

        // Then
        #expect(viewState.legacyData == example.expected)
    }

    /// 驗證 App 的三種舊資料狀態各對映成共用模組的狀態
    @Test("舊資料的狀態逐一對映成共用模組的狀態")
    func sharedState_三種舊資料狀態_逐一對映() {
        // Given
        let states: [LegacyDataState] = [.absent, .pendingImport, .imported]

        // When
        let sharedStates = states.map(\.sharedState)

        // Then
        #expect(sharedStates == [.ABSENT, .PENDING_IMPORT, .IMPORTED])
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

    /// 驗證要由使用者決定時，SwiftData 打不開才使用失敗畫面，其他原因從詢問到執行都停在阻擋畫面
    ///
    /// - Parameter example: 共用模組的處置畫面與預期的畫面
    @Test(
        "SwiftData 打不開時使用失敗畫面，其他原因停在阻擋畫面",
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
                offersMigrationStatus: false,
                hidesContentWhileLocked: false
            ),
            confirmation: nil,
            hasFailedUnlock: false,
            resolvingCode: nil,
            isMigrationStatusPresented: false
        )

        // When
        let viewState = AppSessionViewState(makeState(phase: phase), reader: reader)

        // Then
        let expectedBlock = LaunchBlock(reason: .stateFileUnreadable(canRebuildFromLedger: false))
        #expect(viewState.phase == .blocked(LaunchBlockViewState(block: expectedBlock)))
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
                .legacyStoreUnavailable(PersistenceFailureViewState(phase: .relaunchRequired))
            }
        }
    }

    /// 裝置上 SwiftData 資料的狀態
    struct LegacyDataExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的狀態
        static let all: [LegacyDataExample] = [
            Self(testDescription: "主內容還不能出現，不知道狀態", legacyData: nil, expected: .absent),
            Self(testDescription: "沒有舊資料", legacyData: .absent, expected: .absent),
            Self(testDescription: "還沒匯入", legacyData: .pendingImport, expected: .pendingImport),
            Self(testDescription: "已經匯入", legacyData: .imported, expected: .imported),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 共用模組知道的舊資料狀態，不知道時為 `nil`
        let legacyData: LegacyDataState?

        /// 預期對映成的狀態
        let expected: LegacyDataState
    }

    /// 要由使用者決定時的一種狀況
    struct PromptExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的狀況
        static let allCases: [PromptExample] = [
            Self(
                testDescription: "共用資料庫不能使用，上次選的事沒有通過驗證",
                explanation: LaunchExplanation(
                    block: LaunchBlock(reason: .sharedUnavailable(.fileMissing))
                ),
                hasFailedUnlock: true,
                expected: .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(reason: .sharedUnavailable(.fileMissing)),
                        hasFailedUnlock: true
                    )
                )
            ),
            Self(
                testDescription: "共用模組表示上次選的事沒有做完",
                explanation: LaunchExplanation(
                    block: LaunchBlock(reason: .sharedUnavailable(.fileMissing))
                ),
                hasFailedResolution: true,
                expected: .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(
                            reason: .sharedUnavailable(.fileMissing),
                            hasFailedResolution: true
                        )
                    )
                )
            ),
            Self(
                testDescription: "正在詢問要不要移開共用資料庫",
                explanation: LaunchExplanation(
                    block: LaunchBlock(reason: .sharedUnavailable(.fileMissing))
                ),
                confirmationCode: "moveSharedLedgerAside",
                expected: .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(reason: .sharedUnavailable(.fileMissing)),
                        confirmation: .moveSharedLedgerAside
                    )
                ),
                isPresentingModal: true
            ),
            Self(
                testDescription: "開著資料遷移狀態頁",
                explanation: LaunchExplanation(
                    block: LaunchBlock(reason: .switchNotCompleted(.insufficientSpace))
                ),
                showsMigrationStatus: true,
                expected: .blocked(
                    LaunchBlockViewState(
                        block: LaunchBlock(reason: .switchNotCompleted(.insufficientSpace)),
                        isMigrationStatusPresented: true
                    )
                ),
                isPresentingModal: true
            ),
            Self(
                testDescription: "從阻擋畫面選了復原，正在詢問",
                explanation: LaunchExplanation(block: backupFailedBlock),
                confirmationCode: "recoverLegacyStore",
                expected: .blocked(
                    LaunchBlockViewState(
                        block: backupFailedBlock,
                        confirmation: .recoverLegacyStore
                    )
                ),
                isPresentingModal: true
            ),
            Self(
                testDescription: "已經確認復原，正在搬移檔案",
                explanation: LaunchExplanation(block: backupFailedBlock),
                resolvingCode: "recoverLegacyStore",
                expected: .blocked(LaunchBlockViewState(block: backupFailedBlock))
            ),
            Self(
                testDescription: "從阻擋畫面復原失敗",
                explanation: LaunchExplanation(
                    block: backupFailedBlock,
                    recoveryFailureReason: "disk is full"
                ),
                expected: .blocked(
                    LaunchBlockViewState(
                        block: backupFailedBlock,
                        recoveryFailureReason: "disk is full"
                    )
                )
            ),
            Self(
                testDescription: "SwiftData 是主要來源卻打不開",
                explanation: LaunchExplanation(block: nil),
                expected: .legacyStoreUnavailable(PersistenceFailureViewState())
            ),
            Self(
                testDescription: "SwiftData 是主要來源卻打不開，復原失敗後又在詢問",
                explanation: LaunchExplanation(block: nil, recoveryFailureReason: "disk is full"),
                confirmationCode: "recoverLegacyStore",
                expected: .legacyStoreUnavailable(
                    PersistenceFailureViewState(
                        recoveryFailureReason: "disk is full",
                        isConfirmingRecovery: true
                    )
                ),
                isPresentingModal: true
            ),
        ]

        /// 匯入前備份不了 SwiftData，可以選擇復原它的阻擋畫面
        private static let backupFailedBlock = LaunchBlock(
            reason: .switchNotCompleted(.backupFailed),
            legacyStore: .pending(orderCount: nil)
        )

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 交給共用模組保管的說明
        let explanation: LaunchExplanation

        /// 正在詢問的處置代碼，沒有在詢問時為 `nil`
        var confirmationCode: String?

        /// 共用模組是否表示上次選的事沒有做完
        var hasFailedResolution = false

        /// 是否提供並開著資料遷移狀態頁
        var showsMigrationStatus = false

        /// 上次選的事是否沒有通過驗證
        var hasFailedUnlock = false

        /// 正在執行的處置代碼，沒有在執行時為 `nil`
        var resolvingCode: String?

        /// 預期的畫面
        let expected: AppSessionViewState.Phase

        /// 預期是否正在呈現確認視窗或狀態頁
        var isPresentingModal = false
    }
}

// MARK: - Private Method

private extension AppSessionViewStateTests {

    /// 建立共用模組的 App 狀態
    ///
    /// - Parameters:
    ///   - phase: 啟動階段
    ///   - lock: 鎖定狀態，預設沒有啟用 App 鎖定
    ///   - language: 使用者選用的語言，預設是正體中文
    ///   - telemetryConsent: 是否同意收集紀錄，預設是已經選了不同意
    ///   - legacyData: 舊資料的狀態
    ///   - lateFailureCount: 畫面關閉後才失敗的寫入總數
    /// - Returns: 共用模組的 App 狀態
    func makeState(
        phase: any LaunchPhase,
        lock: SharedPresentation.session.AppLockState? = nil,
        language: SharedCapabilities.PreferredLanguage = .TRADITIONAL_CHINESE,
        telemetryConsent: SharedCapabilities.TelemetryConsent = .DENIED,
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
                isScreenLockMissing: false,
                biometryKind: .FACE
            ),
            language: language,
            telemetryConsent: telemetryConsent,
            legacyData: legacyData,
            lateFailureCount: lateFailureCount
        )
    }

    /// 建立沒有在詢問的處置畫面
    ///
    /// - Parameters:
    ///   - explanation: 交給共用模組保管的說明
    ///   - hasFailedUnlock: 上一次選的動作是否沒有通過驗證
    /// - Returns: 共用模組的處置畫面
    func makePrompt(
        _ explanation: LaunchExplanation,
        hasFailedUnlock: Bool = false
    ) -> LaunchPhase.NeedsResolution {
        LaunchPhase.NeedsResolution(
            details: SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: [],
                explanation: explanation.text,
                hasFailedResolution: false,
                offersMigrationStatus: false,
                hidesContentWhileLocked: explanation.hidesContentWhileLocked
            ),
            confirmation: nil,
            hasFailedUnlock: hasFailedUnlock,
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
                hasFailedResolution: example.hasFailedResolution,
                offersMigrationStatus: example.showsMigrationStatus,
                hidesContentWhileLocked: false
            ),
            confirmation: example.confirmationCode.map {
                SharedCapabilities.LaunchResolutionOption(
                    code: $0,
                    needsConfirmation: true,
                    needsUnlock: false
                )
            },
            hasFailedUnlock: example.hasFailedUnlock,
            resolvingCode: example.resolvingCode,
            isMigrationStatusPresented: example.showsMigrationStatus
        )
    }
}
