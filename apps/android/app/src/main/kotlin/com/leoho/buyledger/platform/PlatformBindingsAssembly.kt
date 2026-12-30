package com.leoho.buyledger.platform

import android.content.Context
import android.util.Log
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.eventFlow
import com.leoho.buyledger.AppDirectories
import com.leoho.buyledger.platform.backend.BackendSettings
import com.leoho.buyledger.platform.backend.DeviceAppCheckTokenSource
import com.leoho.buyledger.platform.backend.FirebaseAppCheckTokenFetcher
import com.leoho.buyledger.platform.backend.makeHttpEngine
import com.leoho.buyledger.platform.biometrics.DeviceBiometricAuthenticator
import com.leoho.buyledger.platform.calendar.DeviceCalendarReminderScheduler
import com.leoho.buyledger.platform.credentials.BlockstoreCredentialEntryStore
import com.leoho.buyledger.platform.credentials.DeviceCredentialStorage
import com.leoho.buyledger.platform.preferences.DeviceAppLanguage
import com.leoho.buyledger.platform.preferences.DevicePreferenceStorage
import com.leoho.buyledger.platform.preferences.StoredPreferences
import com.leoho.buyledger.platform.preferences.TelemetryConsentFile
import com.leoho.buyledger.platform.preferences.makePreferenceValuesWithoutFile
import com.leoho.buyledger.platform.preferences.openUserPreferences
import com.leoho.buyledger.platform.telemetry.FirebaseTelemetrySdk
import com.leoho.buyledger.platform.telemetry.startTelemetry
import com.leoho.buyledger.shared.bridge.AndroidAiSummaryBindings
import com.leoho.buyledger.shared.bridge.AndroidDeviceBindings
import com.leoho.buyledger.shared.bridge.AndroidNetworkBindings
import com.leoho.buyledger.shared.bridge.AndroidPlatformBindings
import com.leoho.buyledger.shared.bridge.makeBackendNetworkBindings
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import io.ktor.client.engine.HttpClientEngine
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.plus
import java.io.IOException
import java.time.ZoneId
import java.util.Calendar
import java.util.Locale

/**
 * 組裝交給共用模組的平台功能，App 與測試環境共用
 *
 * 建立共用容器時就要交出，這時沒有 Activity，資料庫也還沒開啟，所以實作在被呼叫時才取用它們
 *
 * 偏好設定例外，這裡會等待讀完檔案，第一個畫面才知道要不要鎖定；使用者同意收集紀錄時，也在這裡開始，才收得到
 * 啟動途中的當機。放在這個函式裡，測試經過的步驟才和 App 相同
 *
 * @param context application context，讀取系統設定的能力使用
 * @param activityBridge 需要 Activity 的能力取得目前 Activity 的途徑
 * @param directories App 自己的檔案所在的位置，需要保存檔案的能力由此取得檔案
 * @param backend 後端與 Firebase 的設定；測試傳入空的內容，不會送出請求
 * @param timeZone 裝置目前的時區，和畫面顯示日期時使用同一個
 * @param processLifecycle 整個行程的生命週期
 * @param processScope 和行程同壽命的工作，在主執行緒執行
 * @param ioDispatcher 讀寫檔案與行事曆的派送器
 * @return 建立共用容器時傳入的平台功能；測試會把對外的能力換成替身
 */
fun makePlatformBindings(
    context: Context,
    activityBridge: ActivityBridge,
    directories: AppDirectories,
    backend: BackendSettings,
    timeZone: StateFlow<ZoneId>,
    processLifecycle: Lifecycle,
    processScope: CoroutineScope,
    ioDispatcher: CoroutineDispatcher,
): AndroidPlatformBindings {
    val biometrics = DeviceBiometricAuthenticator(context, activityBridge)
    val preferences =
        makePreferenceStorage(context, directories, biometrics::isAvailable, processScope, ioDispatcher)
    val telemetry = startTelemetry(
        backend = backend,
        makeSdk = { firebase -> FirebaseTelemetrySdk(context, firebase) },
        savedConsent = PreferencesCodec(preferences).read().telemetryConsent,
        scope = processScope,
        logWarning = { message -> Log.w("Telemetry", message) },
    )
    val httpEngine = makeHttpEngine()
    return AndroidPlatformBindings(
        nameCollator = IcuNameCollator(locale = { currentAppLocale(context) }),
        storeFaultReporter = LogStoreFaultReporter(),
        network = makeNetworkBindings(context, httpEngine, backend, ioDispatcher),
        aiSummary = AndroidAiSummaryBindings(
            generator = LkaiSummaryGenerator(
                engine = httpEngine,
                logWarning = { message -> Log.w("AiSummary", message) },
            ),
            userCredentials = DeviceCredentialStorage(
                entries = BlockstoreCredentialEntryStore(context),
                // 發佈後不可改，否則找不到已經存過的金鑰
                keyPrefix = "${context.packageName}.user-credentials.",
                logWarning = { message -> Log.w("UserCredentials", message) },
            ),
        ),
        device = AndroidDeviceBindings(
            preferences = preferences,
            biometrics = biometrics,
            calendar = DeviceCalendarSource(
                timeZone = timeZone,
                firstWeekday = { firstDayOfWeek(systemLocale(context)) },
            ),
            environmentEvents = DeviceEnvironmentEvents(
                timeZone = timeZone,
                foregroundReturns = processLifecycle.eventFlow.returnsToForeground(),
                clockChanges = context.clockChanges(),
            ),
            calendarReminders = DeviceCalendarReminderScheduler(context, activityBridge, timeZone, ioDispatcher),
            systemSettings = DeviceSystemSettings(context),
            telemetry = telemetry,
        ),
    )
}

/**
 * 一週的第一天，依系統語言的地區決定；個別 App 語言沒有地區，不能用來判斷
 *
 * @param systemLocale 裝置的系統語言
 * @return 1 是週日到 7 是週六
 */
internal fun firstDayOfWeek(systemLocale: Locale): Int = Calendar.getInstance(systemLocale).firstDayOfWeek

/**
 * 建立由後端提供的能力；建立時不連線，也不初始化 Firebase
 *
 * @param context application context
 * @param httpEngine 送出請求的 engine
 * @param backend 後端與 Firebase 的設定
 * @param ioDispatcher 初始化 Firebase 時讀取檔案的派送器
 * @return 匯率、幣別清單與 AI 憑證的能力
 */
internal fun makeNetworkBindings(
    context: Context,
    httpEngine: HttpClientEngine,
    backend: BackendSettings,
    ioDispatcher: CoroutineDispatcher,
): AndroidNetworkBindings = makeBackendNetworkBindings(
    httpEngine = httpEngine,
    host = backend.host,
    appCheckTokens = DeviceAppCheckTokenSource(
        fetcher = backend.firebase
            .takeIf { it.isComplete }
            ?.let { FirebaseAppCheckTokenFetcher(context, it, ioDispatcher) },
        logWarning = { message -> Log.w("AppCheck", message) },
    ),
    logWarning = { message -> Log.w("Backend", message) },
)

/**
 * 建立偏好設定並讀完檔案
 *
 * @param context application context
 * @param directories App 自己的檔案所在的位置
 * @param canAuthenticate 裝置目前能不能驗證是使用者本人，讀不到檔案時用來決定要不要鎖定
 * @param processScope 和行程同壽命的工作
 * @param ioDispatcher 讀寫檔案的派送器
 * @return 已經讀到保存的內容，可以立刻使用
 */
private fun makePreferenceStorage(
    context: Context,
    directories: AppDirectories,
    canAuthenticate: () -> Boolean,
    processScope: CoroutineScope,
    ioDispatcher: CoroutineDispatcher,
): PreferenceStorage {
    val logWarning: (String, IOException) -> Unit = { message, error ->
        Log.w("Preferences", "$message：${error.javaClass.simpleName}")
    }
    return DevicePreferenceStorage(
        values = StoredPreferences(
            dataStore = openUserPreferences(
                file = directories.userPreferences,
                resetRecord = directories.settingsResetRecord,
                scope = processScope + ioDispatcher,
            ),
            makeValuesWithoutFile = {
                makePreferenceValuesWithoutFile(directories.settingsResetRecord, canAuthenticate)
            },
            scope = processScope,
            logWarning = logWarning,
        ),
        telemetryConsent = TelemetryConsentFile(directories.telemetryConsent, logWarning),
        appLanguage = DeviceAppLanguage(context, processScope),
    )
}
