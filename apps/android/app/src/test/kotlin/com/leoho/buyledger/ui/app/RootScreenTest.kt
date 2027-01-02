package com.leoho.buyledger.ui.app

import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.presentation.session.AppLockState
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試根畫面依啟動階段、設定重設與收集紀錄的選擇顯示的內容 */
class RootScreenTest {

    // spectra-scenario: telemetry-transparency / The first launch asks before anything is collected
    /** 驗證資料可以使用之後，先說明設定重設，再以詢問要不要收集紀錄的畫面蓋住一般介面，選好才顯示內容 */
    @Test
    fun mainCover_資料可以使用_依序說明詢問再顯示分頁() {
        // Given
        val undecided = makeSession(consent = TelemetryConsent.UNDECIDED)
        val decided = TelemetryConsent.entries.filterNot { it == TelemetryConsent.UNDECIDED }

        // When
        val screen = rootScreen(undecided)
        val coverWhileReset = mainCover(undecided, isSettingsResetNoticeNeeded = true)
        val coverBeforeChoosing = mainCover(undecided, isSettingsResetNoticeNeeded = false)
        val coversAfterChoosing = decided.map {
            mainCover(makeSession(consent = it), isSettingsResetNoticeNeeded = false)
        }

        // Then
        assertEquals(RootScreen.Tabs, screen)
        assertEquals(MainCover.SETTINGS_RESET_NOTICE, coverWhileReset)
        assertEquals(MainCover.TELEMETRY_CONSENT, coverBeforeChoosing)
        assertEquals(List(decided.size) { null }, coversAfterChoosing)
    }

    // spectra-scenario: telemetry-transparency / The app lock comes before the question
    /** 驗證鎖住時先顯示分頁上的鎖定畫面，解鎖之後才詢問 */
    @Test
    fun mainCover_鎖住而且還沒選擇_先解鎖再詢問() {
        // When
        val covers = listOf(true, false).map { isLocked ->
            val session = makeSession(isLocked = isLocked, consent = TelemetryConsent.UNDECIDED)
            mainCover(session, isSettingsResetNoticeNeeded = false)
        }

        // Then
        assertEquals(listOf(MainCover.LOCK_SCREEN, MainCover.TELEMETRY_CONSENT), covers)
    }

    /** 驗證鎖住而且還沒說明設定重設時，先顯示鎖定畫面，解鎖之後才說明 */
    @Test
    fun mainCover_鎖住而且需要說明設定重設_先解鎖再說明() {
        // When
        val covers = listOf(true, false).map { isLocked ->
            val session = makeSession(isLocked = isLocked, consent = TelemetryConsent.DENIED)
            mainCover(session, isSettingsResetNoticeNeeded = true)
        }

        // Then
        assertEquals(listOf(MainCover.LOCK_SCREEN, MainCover.SETTINGS_RESET_NOTICE), covers)
    }

    /** 驗證資料還不能使用時顯示啟動階段的畫面，沒有一般介面可以蓋住 */
    @Test
    fun rootScreen_資料還不能使用_顯示啟動階段的畫面() {
        // Given
        val needsResolution = LaunchPhase.NeedsResolution(
            LaunchReadiness.NeedsResolution(
                resolutions = emptyList(),
                explanation = "UNREADABLE",
                hasFailedResolution = false,
                offersMigrationStatus = false,
                hidesContentWhileLocked = false,
            ),
        )
        val phases = listOf(
            LaunchPhase.Preparing(isUpdatingData = false),
            LaunchPhase.Preparing(isUpdatingData = true),
            needsResolution,
            LaunchPhase.RelaunchRequired,
        )

        // When
        val screens = phases.map { rootScreen(makeSession(it, consent = TelemetryConsent.UNDECIDED)) }

        // Then
        val expected = listOf(
            RootScreen.Blank,
            RootScreen.Preparing,
            RootScreen.LedgerUnavailable(needsResolution),
            RootScreen.RelaunchRequired,
        )
        assertEquals(expected, screens)
    }

    /**
     * 建立 App 層級的狀態
     *
     * @param phase 啟動階段
     * @param isLocked 是否鎖住
     * @param consent 使用者是否同意收集紀錄
     * @return 沒有失敗寫入的狀態
     */
    private fun makeSession(
        phase: LaunchPhase = LaunchPhase.DataAvailable,
        isLocked: Boolean = false,
        consent: TelemetryConsent,
    ): AppSessionState = AppSessionState(
        phase = phase,
        lock = AppLockState(
            isEnabled = isLocked,
            isLocked = isLocked,
            isAuthenticating = false,
            hasFailedAuthentication = false,
            isScreenLockMissing = false,
            biometryKind = BiometryKind.FINGERPRINT,
        ),
        language = PreferredLanguage.TRADITIONAL_CHINESE,
        telemetryConsent = consent,
        legacyData = LegacyDataState.ABSENT,
        lateFailureCount = 0,
    )
}
