package com.leoho.buyledger.platform

import android.app.Activity
import androidx.appcompat.app.AppCompatActivity
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.settings.SettingsAlert
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertSame
import org.junit.Rule

/** 以測試用的驗證能力，檢查共用 Store 要求的能力怎麼取得正式的 `MainActivity` */
class ActivityBridgeTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("ActivityBridgeTest")

    /** 代替正式實作的驗證能力，開始行程時建立 */
    private lateinit var authenticator: PromptingAuthenticator

    /** 使用 [authenticator] 的行程 */
    private val process: TestProcess = installation.start(
        overrides = { bridge ->
            authenticator = PromptingAuthenticator(bridge)
            withFakePlatform(biometric = authenticator)
        },
    )

    /** 要求驗證的共用 Store */
    private var openedStore: Store<SettingsState, SettingsIntent, SettingsOutput>? = null

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉 Store 與畫面，並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        composeRule.runOnUiThread { openedStore?.close() }
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證等待結果期間旋轉時接到新的 Activity，不重新要求，重複回報也只有一個結果 */
    @Test
    fun request_等待期間旋轉_接到新的Activity而且只回報一次() {
        // Given
        val screen = launch()
        val store = enableAppLock()
        screen.waitUntil { authenticator.prompts.isNotEmpty() }
        val prompt = authenticator.prompts.single()

        // When
        screen.rotate()
        val rotatedActivity = screen.activity
        val connectedActivity = screen.onMain { prompt.activity }
        screen.onMain { repeat(2) { prompt.answer(AuthenticationResult.SUCCESS) } }
        screen.waitUntil { store.state.value.preferences.isBiometricUnlockEnabled }

        // Then
        assertSame<Activity?>(rotatedActivity, connectedActivity)
        assertEquals(listOf(true, false), prompt.connections)
        assertEquals(listOf(AuthenticationResult.SUCCESS), authenticator.results)
        assertNull(prompt.activity, "有結果之後還持有 Activity")
    }

    /** 驗證等待結果期間 Activity 結束時回報取消 */
    @Test
    fun request_等待期間Activity結束_回報取消() {
        // Given
        val screen = launch()
        val store = enableAppLock()
        screen.waitUntil { authenticator.prompts.isNotEmpty() }
        val activity = screen.activity

        // When
        screen.onMain { activity.finish() }
        screen.waitUntil { store.state.value.alert != null }

        // Then
        assertEquals(SettingsAlert.AUTHENTICATION_FAILED, store.state.value.alert)
        assertEquals(listOf(AuthenticationResult.CANCELLED), authenticator.results)
        assertNull(authenticator.prompts.single().activity, "結束之後還持有 Activity")
    }

    /**
     * 開啟 App
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = composeRule.launchMainActivity().also { openedScreen = it }

    /**
     * 以共用的設定 Store 要求啟用 App 鎖定，它會先要求驗證
     *
     * @return 正在等待驗證結果的 Store
     */
    private fun enableAppLock(): Store<SettingsState, SettingsIntent, SettingsOutput> = composeRule.runOnUiThread {
        val store = process.dependencies.environment.makeSettingsStore(appVersion = "3.0.0 (1)")
        openedStore = store
        store.send(SettingsIntent.AppLockToggled(isEnabled = true))
        store
    }
}

/**
 * 經 [ActivityBridge] 顯示驗證畫面的能力，結果由測試決定
 *
 * @property bridge 取得目前 Activity 的途徑
 */
private class PromptingAuthenticator(private val bridge: ActivityBridge) : BiometricAuthenticator {

    /** 顯示過的驗證畫面 */
    val prompts = mutableListOf<TestPrompt>()

    /** 回傳給共用 Store 的每一個結果 */
    val results = mutableListOf<AuthenticationResult>()

    /**
     * 一定可以驗證
     *
     * @return `true`
     */
    override fun isAvailable(): Boolean = true

    /**
     * 沒有指定種類
     *
     * @return [BiometryKind.UNAVAILABLE]
     */
    override fun biometryKind(): BiometryKind = BiometryKind.UNAVAILABLE

    /**
     * 顯示驗證畫面並等待結果
     *
     * @param purpose 不使用
     * @return 測試決定的結果；沒有結果時為取消
     */
    override suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult {
        val prompt = TestPrompt()
        prompts += prompt
        val result = bridge.request(prompt) ?: AuthenticationResult.CANCELLED
        results += result
        return result
    }
}

/** 代替系統驗證畫面的要求，記下每次接到 Activity */
private class TestPrompt : ActivityRequest<AuthenticationResult> {

    /** 每次接到 Activity 時是不是第一次 */
    val connections = mutableListOf<Boolean>()

    /** 目前接著的 Activity */
    var activity: AppCompatActivity? = null
        private set

    /** 最近一次接到 Activity 時收到的回報函式 */
    private var report: ((AuthenticationResult?) -> Unit)? = null

    /**
     * 記下目前的 Activity
     *
     * @param activity 目前的 Activity
     * @param isFirstConnection 是不是第一次
     * @param report 回報結果
     */
    override fun connect(
        activity: AppCompatActivity,
        isFirstConnection: Boolean,
        report: (AuthenticationResult?) -> Unit,
    ) {
        connections += isFirstConnection
        this.activity = activity
        this.report = report
    }

    /** 放開目前的 Activity */
    override fun disconnect() {
        activity = null
    }

    /**
     * 使用者完成驗證
     *
     * @param result 驗證的結果
     */
    fun answer(result: AuthenticationResult) {
        report?.invoke(result)
    }
}
