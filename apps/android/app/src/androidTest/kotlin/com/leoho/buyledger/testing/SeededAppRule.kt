package com.leoho.buyledger.testing

import android.os.Bundle
import androidx.compose.ui.test.junit4.ComposeTestRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AISummaryGenerator
import com.leoho.buyledger.shared.capabilities.BackendAIService
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import org.junit.rules.ExternalResource
import kotlin.time.Duration
import kotlin.time.Instant

/**
 * 以種子資料與平台功能的替身開啟正式的 App，測試結束時關閉畫面並刪除檔案
 *
 * @property composeRule 讀取畫面內容的規則，順序要在這個規則外面
 * @param name 測試類別的名稱
 */
class SeededAppRule(private val composeRule: ComposeTestRule, name: String) : ExternalResource() {

    /** 和裝置上的 App 隔離的安裝 */
    val installation = TestInstallation(name)

    /** 執行中的行程，[launch] 之後才能使用 */
    lateinit var process: TestProcess
        private set

    /** 目前的畫面 */
    private var screen: ScreenDriver? = null

    /**
     * 寫入種子資料並開啟 App；一個測試只能呼叫一次
     *
     * @param profile 種子的組合
     * @param preferences 開啟之前已經保存的偏好設定，鍵名使用 `PreferencesCodec` 的常數
     * @param biometric 本機驗證
     * @param calendar 行事曆提醒
     * @param aiSummary AI 摘要
     * @param backendAI 後端發放的憑證與模型選單
     * @param userCredentials 自填金鑰
     * @param systemSettings 開啟系統設定
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @param elapsed 寫入種子資料之後經過多久才開啟 App，種子裡的日期不會跟著改變
     * @return 操作畫面的物件
     */
    fun launch(
        profile: SeedProfile,
        preferences: Map<String, Any> = emptyMap(),
        biometric: FakeBiometricAuthenticator = FakeBiometricAuthenticator(),
        calendar: CalendarReminderScheduler = FakeCalendarReminders(),
        aiSummary: AISummaryGenerator = FakeAISummaryGenerator(),
        backendAI: BackendAIService = FakeBackendAI(),
        userCredentials: SecureCredentialStorage = FakeUserCredentials(),
        systemSettings: SystemSettingsOpener = FakeSystemSettings(),
        faults: LedgerFaults = LedgerFaults(),
        elapsed: Duration = Duration.ZERO,
    ): ScreenDriver {
        // 重新啟動之後仍是同一份
        val storage = FakePreferences(preferences)
        val start = { now: Instant ->
            installation.start(
                overrides = {
                    withFakePlatform(
                        biometric = biometric,
                        calendar = calendar,
                        aiSummary = aiSummary,
                        backendAI = backendAI,
                        userCredentials = userCredentials,
                        preferences = storage,
                        systemSettings = systemSettings,
                    )
                },
                faults = faults,
                now = now,
                timeZone = SeedFixtures.TIME_ZONE,
            )
        }
        process = start(SeedFixtures.NOW)
        process.seed(profile)
        if (elapsed > Duration.ZERO) {
            installation.stop()
            process = start(SeedFixtures.NOW + elapsed)
        }
        return composeRule.launchMainActivity().also { screen = it }
    }

    /**
     * 進入背景直到鎖定，回到前景看到鎖定畫面之後才解鎖；開啟時的偏好設定要啟用 App 鎖定
     *
     * @param gate 開啟時交給本機驗證的關卡
     */
    fun lockAndUnlock(gate: TestGate) {
        val openedScreen = checkNotNull(screen) { "還沒有開啟 App" }
        val lockedTitle = openedScreen.string(R.string.settings_preference_label_app_locked)
        val session = process.dependencies.session
        gate.hold()
        openedScreen.moveToBackground()
        openedScreen.waitUntil { session.state.value.lock.isLocked }
        openedScreen.returnToForeground()
        openedScreen.waitForText(lockedTitle)
        gate.release()
        openedScreen.waitUntilGone(lockedTitle)
    }

    /**
     * 模擬行程在背景被終止，使用者再回到 App；之後的 [process] 是新的行程
     *
     * @param editSavedState 修改系統保存的畫面狀態
     */
    fun simulateProcessDeath(editSavedState: (Bundle) -> Unit = {}) {
        process = installation.simulateProcessDeath(checkNotNull(screen) { "還沒有開啟 App" }, editSavedState)
    }

    /**
     * 關閉畫面並結束行程，再從頭開啟 App；檔案與替身不變，之後的 [process] 是新的行程
     *
     * @return 操作新畫面的物件
     */
    fun reopen(): ScreenDriver {
        checkNotNull(screen) { "還沒有開啟 App" }.close()
        process = installation.restart()
        return composeRule.launchMainActivity().also { screen = it }
    }

    /** 關閉畫面並刪除測試建立的檔案 */
    override fun after() {
        screen?.close()
        installation.delete()
    }
}
