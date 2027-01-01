package com.leoho.buyledger.platform.biometrics

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withMockPlatform
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assume.assumeFalse
import org.junit.Assume.assumeTrue
import org.junit.Rule
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試系統的驗證畫面沒有通過時的結果，與前後兩次驗證的順序；通過驗證需要在裝置上操作，不在這裡測試 */
class DeviceBiometricAuthenticatorTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("DeviceBiometricAuthenticatorTest")

    /** 正式的本機驗證，其他能力是替身 */
    private val authenticator =
        installation
            .start(overrides = { withMockPlatform(biometric = device.biometrics) })
            .bindings.device.biometrics

    /** 等待驗證結果的工作 */
    private val scope = CoroutineScope(Dispatchers.Default)

    /** 收到的每一個結果 */
    private val results = CopyOnWriteArrayList<AuthenticationResult>()

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        scope.cancel()
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證裝置沒有登記生物辨識也沒有螢幕鎖定時，要求驗證的結果是失敗 */
    @Test
    fun authenticate_裝置沒有任何驗證方式_結果是失敗() {
        // Given
        assumeFalse("裝置設定了螢幕鎖定", authenticator.isAvailable())
        val screen = launch()

        // When
        requestAuthentication()
        screen.waitUntil { results.isNotEmpty() }

        // Then
        assertEquals<List<AuthenticationResult>>(listOf(AuthenticationResult.FAILURE), results)
    }

    /** 驗證系統的驗證畫面顯示時旋轉，再返回時回報一次取消，App 仍在前景 */
    @Test
    fun authenticate_旋轉後返回_回報一次取消() {
        // Given
        assumeTrue("裝置沒有設定螢幕鎖定", authenticator.isAvailable())
        val screen = launch()
        requestAuthentication()
        screen.waitForSystemScreen()

        // When
        screen.rotate()
        screen.waitForSystemScreen()
        val resultsBeforeGoingBack = results.toList()
        assertInForeground(screen)
        screen.cancelSystemScreen()
        screen.waitUntil { results.isNotEmpty() }

        // Then
        assertInForeground(screen)
        assertEquals(emptyList(), resultsBeforeGoingBack)
        assertEquals<List<AuthenticationResult>>(listOf(AuthenticationResult.CANCELLED), results)
    }

    /** 驗證上一次取消後立刻再要求時，驗證畫面會再顯示，返回之前沒有收到上一次的取消 */
    @Test
    fun authenticate_取消後立刻再要求_再次顯示而且返回才回報取消() {
        // Given
        assumeTrue("裝置沒有設定螢幕鎖定", authenticator.isAvailable())
        val screen = launch()
        val first = requestAuthentication()
        val firstPrompt = screen.waitForSystemScreen()

        // When
        runBlocking { first.cancelAndJoin() }
        requestAuthentication()
        screen.waitForSystemScreen(previousWindowId = firstPrompt)
        val resultsBeforeGoingBack = results.toList()
        assertInForeground(screen)
        screen.cancelSystemScreen()
        screen.waitUntil { results.isNotEmpty() }

        // Then
        assertInForeground(screen)
        assertEquals(emptyList(), resultsBeforeGoingBack)
        assertEquals<List<AuthenticationResult>>(listOf(AuthenticationResult.CANCELLED), results)
    }

    /** 驗證系統的驗證畫面顯示時離開 App，離開時就回報取消，回來後可以再驗證一次 */
    @Test
    fun authenticate_驗證時離開App_離開時回報取消而且回來後再次顯示() {
        // Given
        assumeTrue("裝置沒有設定螢幕鎖定", authenticator.isAvailable())
        val screen = launch()
        requestAuthentication()
        val firstPrompt = screen.waitForSystemScreen()

        // When
        screen.moveToBackground()
        val resultsBeforeReturning = results.toList()
        screen.returnToForeground()
        requestAuthentication()
        screen.waitForSystemScreen(previousWindowId = firstPrompt)
        assertInForeground(screen)
        screen.cancelSystemScreen()
        screen.waitUntil { results.size == 2 }

        // Then
        assertInForeground(screen)
        assertEquals<List<AuthenticationResult>>(listOf(AuthenticationResult.CANCELLED), resultsBeforeReturning)
        assertEquals(List(2) { AuthenticationResult.CANCELLED }, results.toList())
    }

    /**
     * 開啟 App
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = composeRule.launchMainActivity().also { openedScreen = it }

    /**
     * 要求驗證，結果加入 [results]
     *
     * @return 等待結果的工作
     */
    private fun requestAuthentication(): Job =
        scope.launch { results += authenticator.authenticate(BiometricAuthenticationPurpose.UNLOCK_APP) }

    /**
     * 確認 App 仍在前景；返回操作送到 App 時，它會結束或進入背景，驗證也會因此取消
     *
     * @param screen 開著的 App
     */
    private fun assertInForeground(screen: ScreenDriver) {
        val activity = screen.activity
        assertFalse(activity.isFinishing, "App 已經結束")
        assertEquals(Lifecycle.State.RESUMED, activity.lifecycle.currentState, "App 不在前景")
    }
}
