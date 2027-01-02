@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 App 層級 Store 的啟動處置：確認、執行與失敗 */
class AppSessionResolutionTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

    /** 驗證不需確認也不需解鎖的處置立刻交給平台，帶著代碼與說明字串 */
    @Test
    fun send_選擇不需確認的處置_立刻交給平台執行() = fixture.test {
        // Given
        startBlocked(fixture, blocked(retryOption))

        // When
        send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
            prompting { copy(resolvingCode = retryOption.code) }
        }

        // Then
        finishResolving(fixture)
        assertEquals(listOf("retry" to "ledgerDamaged"), fixture.preparer.resolutions)
    }

    /** 驗證鎖定時不需解鎖的處置直接執行，不要求驗證 */
    @Test
    fun send_鎖定時選擇不需解鎖的處置_不驗證直接執行() = fixture.test(isProtected = true) {
        // Given
        startBlocked(fixture, blocked(retryOption))

        // When
        send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
            prompting { copy(resolvingCode = retryOption.code) }
        }

        // Then
        finishResolving(fixture)
        assertEquals(emptyList(), fixture.authenticator.purposes)
    }

    /** 驗證沒有列出的處置代碼不執行 */
    @Test
    fun send_選擇沒有列出的處置_不執行() = fixture.test {
        // Given
        startBlocked(fixture, blocked(retryOption))

        // When
        send(AppSessionIntent.ResolutionSelected(moveAsideOption.code))

        // Then
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證處置執行中再次選擇沒有作用 */
    @Test
    fun send_執行中再次選擇_只執行一次() = fixture.test {
        // Given
        val gate = CompletableDeferred<Unit>()
        fixture.preparer.whileResolving = { gate.await() }
        startBlocked(fixture, blocked(retryOption))
        send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
            prompting { copy(resolvingCode = retryOption.code) }
        }

        // When
        send(AppSessionIntent.ResolutionSelected(retryOption.code))
        gate.complete(Unit)

        // Then
        finishResolving(fixture)
        assertEquals(1, fixture.preparer.resolutions.size)
    }

    // spectra-scenario: honest-state-feedback / Recovery instruction is actionable
    /** 驗證需要確認的處置只顯示確認訊息，什麼都不執行 */
    // spectra-scenario: persistence-failure-recovery / Activating the action only asks for confirmation
    @Test
    fun send_選擇需要確認的處置_只顯示確認訊息() = fixture.test {
        // Given
        startBlocked(fixture, blocked(confirmOption))

        // When
        send(AppSessionIntent.ResolutionSelected(confirmOption.code)) {
            prompting { copy(confirmation = confirmOption) }
        }

        // Then
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證同意確認後只執行一次，做完顯示主內容 */
    @Test
    fun send_同意確認_執行一次後顯示主內容() = fixture.test {
        // Given
        fixture.preparer.whileResolving = { fixture.preparer.report(LaunchReadiness.DataAvailable) }
        startBlocked(fixture, blocked(confirmOption))
        send(AppSessionIntent.ResolutionSelected(confirmOption.code)) {
            prompting { copy(confirmation = confirmOption) }
        }

        // When
        send(AppSessionIntent.ResolutionConfirmed) {
            prompting { copy(confirmation = null, resolvingCode = confirmOption.code) }
        }

        // Then
        receive(ReadinessReceived(LaunchReadiness.DataAvailable)) { copy(phase = LaunchPhase.DataAvailable) }
        receive(ReadinessReceived(LaunchReadiness.DataAvailable))
        assertEquals(listOf("confirmFirst" to "ledgerDamaged"), fixture.preparer.resolutions)
    }

    /** 驗證處置改變了原因時直接換成新的原因，不會先回到執行前的內容 */
    @Test
    fun send_處置後原因改變_直接顯示新的原因() = fixture.test {
        // Given
        val changed = blocked(retryOption, explanation = "changed")
        fixture.preparer.whileResolving = { fixture.preparer.report(changed) }
        startBlocked(fixture, blocked(retryOption))

        // When
        send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
            prompting { copy(resolvingCode = retryOption.code) }
        }

        // Then
        receive(ReadinessReceived(changed)) { copy(phase = LaunchPhase.NeedsResolution(changed)) }
        receive(ReadinessReceived(changed))
    }

    /**
     * 驗證處置執行中才收到的第一個結果和畫面上的相同時，不會當成處置已經做完
     *
     * @return 測試的執行結果
     */
    @Test
    fun send_執行中收到和畫面相同的第一個結果_仍在執行處置(): TestResult {
        // Given
        val readiness = blocked(retryOption)
        val gate = CompletableDeferred<Unit>()
        fixture.preparer.current = readiness
        fixture.preparer.whileResolving = { gate.await() }
        return fixture.test {
            send(Started)
            send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
                prompting { copy(resolvingCode = retryOption.code) }
            }

            // When
            fixture.preparer.report(readiness)
            gate.complete(Unit)

            // Then
            finishResolving(fixture)
        }
    }

    /** 驗證關閉確認訊息後停在處置畫面，不執行 */
    @Test
    fun send_關閉確認訊息_停在處置畫面且不執行() = fixture.test {
        // Given
        startBlocked(fixture, blocked(confirmOption))
        send(AppSessionIntent.ResolutionSelected(confirmOption.code)) {
            prompting { copy(confirmation = confirmOption) }
        }

        // When
        send(AppSessionIntent.ConfirmationCancelled) { prompting { copy(confirmation = null) } }
        send(AppSessionIntent.ResolutionConfirmed)

        // Then
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證平台執行時丟出錯誤，停在處置畫面並顯示上一次失敗 */
    // spectra-scenario: persistence-failure-recovery / Quarantine failure keeps the blocking state
    @Test
    fun send_平台執行丟出錯誤_停在處置畫面並標記失敗() = fixture.test {
        // Given
        fixture.preparer.whileResolving = { error("error") }
        startBlocked(fixture, blocked(confirmOption))
        send(AppSessionIntent.ResolutionSelected(confirmOption.code)) {
            prompting { copy(confirmation = confirmOption) }
        }

        // When
        send(AppSessionIntent.ResolutionConfirmed) {
            prompting { copy(confirmation = null, resolvingCode = confirmOption.code) }
        }

        // Then
        receive(ResolutionFailed) {
            prompting { copy(details = details.copy(hasFailedResolution = true), resolvingCode = null) }
        }
    }

    /** 驗證處置開始後即使 Store 立刻關閉，仍然執行 */
    @Test
    fun close_處置開始後立刻關閉_仍然執行一次() = runTest {
        // 不用 `StoreTester`：受測的是關閉後的寫入
        // Given
        fixture.preparer.current = blocked(retryOption)
        val store = fixture.openStore(this)

        // When
        store.send(AppSessionIntent.ResolutionSelected(retryOption.code))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("retry" to "ledgerDamaged"), fixture.preparer.resolutions)
    }

    /** 驗證鎖定時要解鎖的處置在驗證失敗時不執行，畫面維持並提示 */
    // spectra-scenario: app-lock / A blocking screen while protection is on
    @Test
    fun send_鎖定時驗證失敗_不執行並提示() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.FAILURE }
        startBlocked(fixture, blocked(moveAsideOption))
        send(AppSessionIntent.ResolutionSelected(moveAsideOption.code)) {
            prompting { copy(confirmation = moveAsideOption) }
        }

        // When
        send(AppSessionIntent.ResolutionConfirmed) {
            copy(pendingResolution = PendingResolution("moveSharedLedgerAside", "ledgerDamaged"))
                .whileAuthenticating()
                .prompting { copy(confirmation = null) }
        }

        // Then
        receive(UnlockFinished(AuthenticationResult.FAILURE)) {
            copy(pendingResolution = null).rejected().prompting { copy(hasFailedUnlock = true) }
        }
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證取消驗證時同樣不執行並提示 */
    @Test
    fun send_鎖定時取消驗證_不執行並提示() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.CANCELLED }
        startBlocked(fixture, blocked(unlockOption))

        // When
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            copy(pendingResolution = PendingResolution("unlockFirst", "ledgerDamaged"))
                .whileAuthenticating()
        }

        // Then
        receive(UnlockFinished(AuthenticationResult.CANCELLED)) {
            copy(pendingResolution = null).rejected().prompting { copy(hasFailedUnlock = true) }
        }
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證裝置沒有設定螢幕鎖定時不執行要解鎖的處置並記下原因，重試仍然可以執行 */
    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    @Test
    fun send_鎖定時裝置沒有螢幕鎖定_不執行並記下原因() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.canAuthenticate = false
        startBlocked(fixture, blocked(retryOption, unlockOption))

        // When
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            copy(pendingResolution = PendingResolution("unlockFirst", "ledgerDamaged"))
                .whileAuthenticating()
        }

        // Then
        receive(UnlockFinished(AuthenticationResult.UNAVAILABLE)) {
            copy(pendingResolution = null)
                .rejected(isScreenLockMissing = true)
                .prompting { copy(hasFailedUnlock = true) }
        }
        assertEquals(emptyList(), fixture.preparer.resolutions)
        assertEquals(emptyList(), fixture.authenticator.purposes)
        send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
            prompting { copy(hasFailedUnlock = false, resolvingCode = retryOption.code) }
        }
        finishResolving(fixture)
        assertEquals(listOf("retry" to "ledgerDamaged"), fixture.preparer.resolutions)
    }

    /** 驗證解鎖成功後執行記住的處置一次，之後顯示主內容 */
    @Test
    fun send_鎖定時解鎖成功_執行一次後顯示主內容() = fixture.test(isProtected = true) {
        // Given
        fixture.preparer.whileResolving = { fixture.preparer.report(LaunchReadiness.DataAvailable) }
        startBlocked(fixture, blocked(moveAsideOption))
        send(AppSessionIntent.ResolutionSelected(moveAsideOption.code)) {
            prompting { copy(confirmation = moveAsideOption) }
        }

        // When
        send(AppSessionIntent.ResolutionConfirmed) {
            copy(pendingResolution = PendingResolution("moveSharedLedgerAside", "ledgerDamaged"))
                .whileAuthenticating()
                .prompting { copy(confirmation = null) }
        }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) {
            copy(pendingResolution = null).unlocked().prompting { copy(resolvingCode = moveAsideOption.code) }
        }
        receive(ReadinessReceived(LaunchReadiness.DataAvailable)) {
            copy(phase = LaunchPhase.DataAvailable)
        }
        receive(ReadinessReceived(LaunchReadiness.DataAvailable))
        assertEquals(listOf("moveSharedLedgerAside" to "ledgerDamaged"), fixture.preparer.resolutions)
    }

    /** 驗證已經解鎖時要解鎖的處置直接執行，不再驗證 */
    @Test
    fun send_已經解鎖時選擇要解鎖的處置_直接執行() = fixture.test(isProtected = true) {
        // Given
        startBlocked(fixture, blocked(unlockOption))
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }

        // When
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            prompting { copy(resolvingCode = unlockOption.code) }
        }

        // Then
        finishResolving(fixture)
        assertEquals(1, fixture.authenticator.purposes.size)
    }

    /** 驗證回到前景的驗證進行中選擇要解鎖的處置時，等那一次的結果 */
    @Test
    fun send_驗證中選擇要解鎖的處置_不再要求並在成功後執行() = fixture.test(isProtected = true) {
        // Given
        val result = CompletableDeferred<AuthenticationResult>()
        fixture.authenticator.respond = { result.await() }
        startBlocked(fixture, blocked(unlockOption))
        activate(fixture) { whileAuthenticating() }

        // When
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            copy(pendingResolution = PendingResolution("unlockFirst", "ledgerDamaged"))
        }
        result.complete(AuthenticationResult.SUCCESS)

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) {
            copy(pendingResolution = null).unlocked().prompting { copy(resolvingCode = unlockOption.code) }
        }
        finishResolving(fixture)
        assertEquals(1, fixture.authenticator.purposes.size)
    }

    /** 驗證解鎖成功前原因已經改變時，不執行原本選的處置 */
    @Test
    fun send_解鎖前原因改變_成功後不執行() = fixture.test(isProtected = true) {
        // Given
        val result = CompletableDeferred<AuthenticationResult>()
        fixture.authenticator.respond = { result.await() }
        startBlocked(fixture, blocked(unlockOption))
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            copy(pendingResolution = PendingResolution("unlockFirst", "ledgerDamaged"))
                .whileAuthenticating()
        }
        val changed = blocked(unlockOption, explanation = "changed")
        deliver(fixture, changed) { copy(phase = LaunchPhase.NeedsResolution(changed)) }

        // When
        result.complete(AuthenticationResult.SUCCESS)

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { copy(pendingResolution = null).unlocked() }
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證沒通過之後由回到前景的驗證解鎖時，提示清掉但不補做原本的處置 */
    @Test
    fun send_沒通過後自動驗證成功_清掉提示且不執行() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.FAILURE }
        startBlocked(fixture, blocked(unlockOption))
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            copy(pendingResolution = PendingResolution("unlockFirst", "ledgerDamaged"))
                .whileAuthenticating()
        }
        receive(UnlockFinished(AuthenticationResult.FAILURE)) {
            copy(pendingResolution = null).rejected().prompting { copy(hasFailedUnlock = true) }
        }

        // When
        fixture.authenticator.respond = { AuthenticationResult.SUCCESS }
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) {
            unlocked().prompting { copy(hasFailedUnlock = false) }
        }
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證再次選擇處置時清掉上一次沒通過的提示 */
    @Test
    fun send_沒通過後再次選擇_清掉提示() = fixture.test(isProtected = true) {
        // Given
        fixture.authenticator.respond = { AuthenticationResult.FAILURE }
        startBlocked(fixture, blocked(unlockOption, retryOption))
        send(AppSessionIntent.ResolutionSelected(unlockOption.code)) {
            copy(pendingResolution = PendingResolution("unlockFirst", "ledgerDamaged"))
                .whileAuthenticating()
        }
        receive(UnlockFinished(AuthenticationResult.FAILURE)) {
            copy(pendingResolution = null).rejected().prompting { copy(hasFailedUnlock = true) }
        }

        // When
        send(AppSessionIntent.ResolutionSelected(retryOption.code)) {
            prompting { copy(hasFailedUnlock = false, resolvingCode = retryOption.code) }
        }

        // Then
        finishResolving(fixture)
    }

    /** 驗證進入背景不關閉處置的確認訊息 */
    @Test
    fun send_確認訊息開著時進入背景_保留確認訊息() = fixture.test {
        // Given
        startBlocked(fixture, blocked(moveAsideOption))
        send(AppSessionIntent.ResolutionSelected(moveAsideOption.code)) {
            prompting { copy(confirmation = moveAsideOption) }
        }

        // When / Then
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND))
    }
}
