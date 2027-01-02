@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 App 層級 Store 的啟動階段 */
class AppSessionLaunchTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

    /** 驗證平台還在判斷時，第一個狀態不顯示任何內容 */
    @Test
    fun makeAppSessionStore_平台還在判斷_第一個狀態是判斷中() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given / When
        val store = fixture.openStore(this)
        val state = store.state.value
        store.close()
        testScheduler.runCurrent()

        // Then
        val expected = AppSessionState(
            phase = LaunchPhase.Preparing(isUpdatingData = false),
            lock = AppLockState(
                isEnabled = false,
                isLocked = false,
                isAuthenticating = false,
                hasFailedAuthentication = false,
                isScreenLockMissing = false,
                biometryKind = BiometryKind.FACE,
            ),
            language = PreferredLanguage.TRADITIONAL_CHINESE,
            telemetryConsent = TelemetryConsent.UNDECIDED,
            lateFailureCount = 0,
        )
        assertEquals(expected, state)
    }

    /** 驗證第一個畫面就知道要處理時，直接顯示處置畫面 */
    // spectra-scenario: persistence-failure-recovery / Degraded launch shows only the failure screen
    // spectra-scenario: persistence-failure-recovery / Failure state is decided before first render
    @Test
    fun makeAppSessionStore_第一個結果就要處理_第一個狀態是處置畫面() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given
        val readiness = blocked(confirmOption)
        fixture.preparer.current = readiness

        // When
        val store = fixture.openStore(this)
        val phase = store.state.value.phase
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(LaunchPhase.NeedsResolution(readiness), phase)
    }

    /** 驗證一開始就知道帳本可用時直接顯示主內容，不經過準備畫面 */
    // spectra-scenario: persistence-failure-recovery / Healthy launch is never blocked
    @Test
    fun makeAppSessionStore_一開始就可用_不經過準備直接可用() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given
        fixture.preparer.current = LaunchReadiness.DataAvailable

        // When
        val store = fixture.openStore(this)
        val phase = store.state.value.phase
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(LaunchPhase.DataAvailable, phase)
    }

    /** 驗證依序收到準備中與資料可用時，先顯示準備畫面再顯示主內容 */
    @Test
    fun send_準備完成_顯示主內容() = fixture.test {
        // Given
        send(Started)

        // When / Then
        deliver(fixture, LaunchReadiness.Preparing(isUpdatingData = true)) {
            copy(phase = LaunchPhase.Preparing(isUpdatingData = true))
        }
        deliver(fixture, LaunchReadiness.DataAvailable) {
            copy(phase = LaunchPhase.DataAvailable)
        }
    }

    /** 驗證帳本可以使用之後，平台送出的其他結果都不採用，開著的畫面不會失去帳本 */
    // spectra-scenario: shared-presentation-store / Work after the launch
    @Test
    fun send_可以使用之後_忽略之後的結果() = fixture.test {
        // Given
        send(Started)
        deliver(fixture, LaunchReadiness.DataAvailable) {
            copy(phase = LaunchPhase.DataAvailable)
        }

        // When / Then
        deliver(fixture, LaunchReadiness.Preparing(isUpdatingData = true))
        deliver(fixture, blocked(retryOption))
    }

    /** 驗證換成另一個原因時，整個處置畫面換新，開著的確認訊息關閉 */
    @Test
    fun send_換成另一個原因_換掉整個處置畫面() = fixture.test {
        // Given
        startBlocked(fixture, blocked(confirmOption, explanation = "first"))
        send(AppSessionIntent.ResolutionSelected(confirmOption.code)) {
            prompting { copy(confirmation = confirmOption) }
        }

        // When / Then
        val next = blocked(retryOption, explanation = "second")
        deliver(fixture, next) { copy(phase = LaunchPhase.NeedsResolution(next)) }
    }

    /** 驗證內容相同的結果再送一次時，保留開著的確認訊息 */
    @Test
    fun send_相同的結果再送一次_保留確認訊息() = fixture.test {
        // Given
        val readiness = blocked(confirmOption)
        startBlocked(fixture, readiness)
        send(AppSessionIntent.ResolutionSelected(confirmOption.code)) {
            prompting { copy(confirmation = confirmOption) }
        }

        // When / Then
        deliver(fixture, readiness)
    }

    // spectra-scenario: shared-ledger-database / Returning to the foreground after a failed read
    /** 驗證資料可以使用之後回到前景才要求補讀，準備中與離開前景都不要求 */
    @Test
    fun send_資料可用後回到前景_要求補讀失敗的內容() = runTest {
        // Given
        val store = fixture.openStore(this)
        store.send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.ACTIVE))
        testScheduler.runCurrent()
        val countWhilePreparing = fixture.reloadFailedReadsCount
        fixture.preparer.results.trySend(LaunchReadiness.DataAvailable)
        testScheduler.runCurrent()

        // When
        store.send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND))
        testScheduler.runCurrent()
        val countInBackground = fixture.reloadFailedReadsCount
        store.send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.ACTIVE))
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(0, 0, 1), listOf(countWhilePreparing, countInBackground, fixture.reloadFailedReadsCount))
        store.close()
    }

    /** 驗證資料可以使用之後才要求更新幣別清單，期限是 7 天，之後再收到結果或回到前景都不再要求 */
    @Test
    fun send_資料變成可用_要求更新一次幣別清單() = fixture.test {
        // Given
        send(Started)
        deliver(fixture, LaunchReadiness.Preparing(isUpdatingData = true)) {
            copy(phase = LaunchPhase.Preparing(isUpdatingData = true))
        }
        assertEquals(emptyList(), fixture.currencyCatalog.refreshMaxAges)

        // When
        deliver(fixture, LaunchReadiness.DataAvailable) {
            copy(phase = LaunchPhase.DataAvailable)
        }
        deliver(fixture, LaunchReadiness.DataAvailable)
        activate(fixture)

        // Then
        assertEquals(listOf(604_800L), fixture.currencyCatalog.refreshMaxAges)
    }

    /** 驗證第一個狀態就可以使用時也要求更新一次，平台再送出相同的結果時不重複要求 */
    @Test
    fun makeAppSessionStore_第一個狀態就可用_要求更新一次幣別清單() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式要求的工作
        // Given
        fixture.preparer.current = LaunchReadiness.DataAvailable
        fixture.preparer.results.trySend(LaunchReadiness.DataAvailable)

        // When
        val store = fixture.openStore(this)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(604_800L), fixture.currencyCatalog.refreshMaxAges)
        store.close()
    }

    /** 驗證更新幣別清單失敗時主內容照常可以使用，也不記錄讀取失敗 */
    @Test
    fun send_更新幣別清單失敗_主內容照常可用() = fixture.test {
        // Given
        fixture.currencyCatalog.refreshError = IllegalStateException("更新失敗")
        send(Started)

        // When / Then：結束時 `StoreTester` 確認狀態沒有其他改變，也沒有記錄錯誤
        deliver(fixture, LaunchReadiness.DataAvailable) {
            copy(phase = LaunchPhase.DataAvailable)
        }
        assertEquals(1, fixture.currencyCatalog.refreshMaxAges.size)
    }

    /** 驗證平台在資料可用之前就結束時記錄讀取失敗，畫面停在原處 */
    @Test
    fun send_準備結束但資料不可用_記錄讀取失敗() = fixture.test(
        runningEffects = observingKeys - AppSessionEffectKey.OBSERVE_LAUNCH,
    ) {
        // Given
        send(Started)

        // When
        fixture.preparer.results.close()

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證帳本打不開的畫面不蓋鎖定畫面，使用者才知道發生什麼事；資料可用後才蓋 */
    @Test
    fun showsLockScreen_啟用鎖定_只在主內容上蓋鎖定畫面() = runTest {
        // 不用 `StoreTester`：受測的是由狀態算出的值
        // Given
        fixture.saveProtection(true)
        fixture.preparer.current = blocked(retryOption)
        val store = fixture.openStore(this)
        val whileBlocked = store.state.value.showsLockScreen

        // When
        fixture.preparer.results.trySend(LaunchReadiness.DataAvailable)
        testScheduler.runCurrent()
        val whenAvailable = store.state.value.showsLockScreen
        store.close()
        testScheduler.runCurrent()

        // Then
        assertFalse(whileBlocked)
        assertTrue(whenAvailable)
    }
}
