@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 App 層級 Store 的 App 鎖定：上鎖、回到前景的驗證、重試與設定改變 */
class AppSessionLockTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

    /** 驗證啟用鎖定時冷啟動的第一個狀態就是鎖定 */
    // spectra-scenario: shared-presentation-store / Launching with app lock enabled
    // spectra-scenario: app-lock / The setting persists across launches
    @Test
    fun makeAppSessionStore_啟用鎖定_第一個狀態就蓋鎖定畫面() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given
        fixture.saveProtection(true)
        fixture.preparer.current = LaunchReadiness.DataAvailable(LegacyDataState.IMPORTED)

        // When
        val store = fixture.openStore(this)
        val state = store.state.value
        store.close()
        testScheduler.runCurrent()

        // Then
        assertTrue(state.lock.isEnabled)
        assertTrue(state.showsLockScreen)
    }

    /** 驗證回到前景時以解鎖的用途驗證一次，成功後解鎖 */
    // spectra-scenario: shared-presentation-store / One unlock serves every window
    @Test
    fun send_回到前景且鎖住_驗證成功後解鎖() = fixture.test(isProtected = true) {
        // Given
        send(Started)

        // When
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }
        assertEquals(listOf(BiometricAuthenticationPurpose.UNLOCK_APP), fixture.authenticator.purposes)
        activate(fixture)
    }

    /** 驗證資料可用而且鎖住時，驗證成功只解除鎖定、露出主內容，不再讀取帳本 */
    // spectra-scenario: app-lock / Authentication success only reveals the content
    @Test
    fun send_資料可用時驗證成功_只解除鎖定不讀取帳本() = fixture.test(isProtected = true) {
        // Given
        val result = CompletableDeferred<AuthenticationResult>()
        fixture.authenticator.respond = { result.await() }
        send(Started)
        deliver(fixture, LaunchReadiness.DataAvailable(LegacyDataState.IMPORTED)) {
            copy(phase = LaunchPhase.DataAvailable, legacyData = LegacyDataState.IMPORTED)
        }
        activate(fixture) {
            assertTrue(showsLockScreen)
            whileAuthenticating()
        }
        assertEquals(1, fixture.reloadFailedReadsCount)

        // When
        result.complete(AuthenticationResult.SUCCESS)

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) {
            val revealed = unlocked()
            assertFalse(revealed.showsLockScreen)
            revealed
        }
        testScope.testScheduler.runCurrent()
        assertEquals(1, fixture.reloadFailedReadsCount)
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證進入背景上鎖，回到前景要再驗證一次 */
    // spectra-scenario: app-lock / Protection on locks and authenticates
    @Test
    fun send_解鎖後進入背景再回來_上鎖並重新驗證() = fixture.test(isProtected = true) {
        // Given
        send(Started)
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }

        // When
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND)) {
            copy(lock = lock.copy(isLocked = true))
        }

        // Then
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }
        assertEquals(2, fixture.authenticator.purposes.size)
    }

    /** 驗證沒有啟用鎖定時，任何場景改變都不上鎖也不驗證 */
    // spectra-scenario: app-lock / Protection off changes nothing
    @Test
    fun send_沒有啟用鎖定_不上鎖也不驗證() = fixture.test {
        // Given
        send(Started)

        // When
        activate(fixture)
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.INACTIVE))
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND))

        // Then
        assertEquals(emptyList(), fixture.authenticator.purposes)
    }

    /** 驗證鎖定中暫時不能操作時不要求驗證，也不改變狀態 */
    @Test
    fun send_鎖定中暫時不能操作_不驗證() = fixture.test(isProtected = true) {
        // Given
        send(Started)

        // When
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.INACTIVE))

        // Then
        assertEquals(emptyList(), fixture.authenticator.purposes)
    }

    /** 驗證暫時不能操作時不上鎖 */
    @Test
    fun send_解鎖後暫時不能操作_不上鎖() = fixture.test(isProtected = true) {
        // Given
        send(Started)
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }

        // When / Then
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.INACTIVE))
    }

    /** 驗證驗證失敗時維持鎖定並記下失敗 */
    @Test
    fun send_解鎖驗證失敗_維持鎖定並記下失敗() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.FAILURE }
        send(Started)

        // When
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.FAILURE)) { rejected() }
    }

    /** 驗證取消驗證和失敗一樣維持鎖定 */
    @Test
    fun send_解鎖驗證取消_維持鎖定並記下失敗() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.CANCELLED }
        send(Started)

        // When
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.CANCELLED)) { rejected() }
    }

    /** 驗證裝置沒有設定螢幕鎖定時維持鎖定並記下原因，不要求系統驗證；手動再檢查一次也一樣 */
    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    @Test
    fun send_裝置沒有螢幕鎖定_維持鎖定並記下要先設定() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.canAuthenticate = false
        send(Started)

        // When
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.UNAVAILABLE)) {
            val waiting = rejected(isScreenLockMissing = true)
            assertTrue(waiting.lock.isLocked)
            waiting
        }
        send(AppSessionIntent.UnlockRequested) {
            copy(lock = lock.copy(isAuthenticating = true, hasFailedAuthentication = false))
        }
        receive(UnlockFinished(AuthenticationResult.UNAVAILABLE)) { rejected(isScreenLockMissing = true) }
        assertEquals(emptyList(), fixture.authenticator.purposes)
    }

    /** 驗證設定好螢幕鎖定再回到 App 時驗證一次，通過後解鎖並清掉原因 */
    // spectra-scenario: app-lock / Setting a screen lock unlocks after returning
    @Test
    fun send_設定螢幕鎖定後回到前景_驗證並解鎖() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.canAuthenticate = false
        send(Started)
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.UNAVAILABLE)) { rejected(isScreenLockMissing = true) }
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND))
        fixture.authenticator.canAuthenticate = true

        // When
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }
        assertEquals(listOf(BiometricAuthenticationPurpose.UNLOCK_APP), fixture.authenticator.purposes)
    }

    /** 驗證已經在驗證時，再次回到前景或要求解鎖都不再要求一次 */
    @Test
    fun send_驗證中再次要求_只驗證一次() = fixture.test(isProtected = true) {
        // Given
        val result = CompletableDeferred<AuthenticationResult>()
        fixture.authenticator.respond = { result.await() }
        send(Started)
        activate(fixture) { whileAuthenticating() }

        // When
        activate(fixture)
        send(AppSessionIntent.UnlockRequested)
        result.complete(AuthenticationResult.SUCCESS)

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }
        assertEquals(1, fixture.authenticator.purposes.size)
    }

    /** 驗證回到前景不清掉上一次的失敗，使用者重試才清掉 */
    @Test
    fun send_失敗後重試_清掉失敗並解鎖() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.FAILURE }
        send(Started)
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.FAILURE)) { rejected() }
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.FAILURE)) { rejected() }

        // When
        fixture.authenticator.respond = { AuthenticationResult.SUCCESS }
        send(AppSessionIntent.UnlockRequested) {
            copy(lock = lock.copy(isAuthenticating = true, hasFailedAuthentication = false))
        }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }
    }

    /** 驗證沒有鎖住時要求解鎖沒有作用 */
    @Test
    fun send_沒有鎖住時要求解鎖_不驗證() = fixture.test {
        // Given
        send(Started)

        // When
        send(AppSessionIntent.UnlockRequested)

        // Then
        assertEquals(emptyList(), fixture.authenticator.purposes)
    }

    /** 驗證回到前景時重新讀取生物辨識種類 */
    @Test
    fun send_回到前景_更新生物辨識種類() = fixture.test {
        // Given
        send(Started)
        fixture.authenticator.kind = BiometryKind.FINGERPRINT

        // When / Then
        activate(fixture)
    }

    /** 驗證設定頁關閉 App 鎖定後立刻解鎖，之後不再上鎖 */
    @Test
    fun send_關閉鎖定設定_解鎖且之後不上鎖() = fixture.test(isProtected = true) {
        // Given
        send(Started)

        // When
        fixture.repository.update { it.copy(isBiometricUnlockEnabled = false) }

        // Then
        receive(ProtectionChanged(isEnabled = false)) {
            copy(lock = lock.copy(isEnabled = false, isLocked = false))
        }
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND))
    }

    /** 驗證啟用 App 鎖定時不立刻鎖住，下次進入背景才鎖 */
    @Test
    fun send_啟用鎖定設定_進入背景才鎖定() = fixture.test {
        // Given
        send(Started)

        // When
        fixture.repository.update { it.copy(isBiometricUnlockEnabled = true) }

        // Then
        receive(ProtectionChanged(isEnabled = true)) { copy(lock = lock.copy(isEnabled = true)) }
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND)) {
            copy(lock = lock.copy(isLocked = true))
        }
    }
}
