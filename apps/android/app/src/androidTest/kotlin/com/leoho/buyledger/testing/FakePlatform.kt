package com.leoho.buyledger.testing

import com.leoho.buyledger.platform.backend.BackendSettings
import com.leoho.buyledger.platform.backend.FirebaseSettings
import com.leoho.buyledger.shared.bridge.AndroidAiSummaryBindings
import com.leoho.buyledger.shared.bridge.AndroidDeviceBindings
import com.leoho.buyledger.shared.bridge.AndroidNetworkBindings
import com.leoho.buyledger.shared.bridge.AndroidPlatformBindings
import com.leoho.buyledger.shared.capabilities.AiCredential
import com.leoho.buyledger.shared.capabilities.AiCredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AiCredentialType
import com.leoho.buyledger.shared.capabilities.AiMenuModel
import com.leoho.buyledger.shared.capabilities.AiMenuProvider
import com.leoho.buyledger.shared.capabilities.AiModelMenuResult
import com.leoho.buyledger.shared.capabilities.AiSummaryEmitter
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.CredentialReadResult
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.capabilities.ExchangeRate
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.capabilities.IssuedAiCredential
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import kotlinx.coroutines.awaitCancellation
import java.math.BigDecimal
import java.math.MathContext
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicInteger
import kotlin.time.Instant

/**
 * 取代全部對外的平台能力，用在 [TestInstallation.start] 的 `overrides`；預設值就能開啟每一個畫面，而且不連線、不詢問權限
 *
 * 要觀察或在途中改變結果時，先建立替身再傳入；要測試正式的實作時，只傳入那一項，例如 `preferences = device.preferences`
 *
 * 逐欄位建立而不用 `copy`：新增平台能力時這裡不能編譯，要先決定使用替身或正式的實作
 *
 * @receiver 正式的平台功能，排序、錯誤紀錄、曆法與環境改變的通知照常使用
 * @param rates 匯率
 * @param currencies 幣別清單
 * @param biometric 本機驗證
 * @param calendar 行事曆提醒
 * @param aiSummary AI 摘要
 * @param backendAi 後端發放的憑證與模型選單
 * @param userCredentials 使用者自填的金鑰
 * @param preferences 偏好設定
 * @param systemSettings 開啟系統設定
 * @param telemetry 收集紀錄的開關
 * @return 換成替身的平台功能，後端發放的憑證是固定的文字
 */
fun AndroidPlatformBindings.withFakePlatform(
    rates: ExchangeRateProvider = FakeExchangeRates(),
    currencies: CurrencyCatalogProvider = FakeCurrencyCatalog(),
    biometric: BiometricAuthenticator = FakeBiometricAuthenticator(),
    calendar: CalendarReminderScheduler = FakeCalendarReminders(),
    aiSummary: AiSummaryGenerator = FakeAiSummaryGenerator(),
    backendAi: BackendAiService = FakeBackendAi(),
    userCredentials: SecureCredentialStorage = FakeUserCredentials(),
    preferences: PreferenceStorage = FakePreferences(),
    systemSettings: SystemSettingsOpener = FakeSystemSettings(),
    telemetry: TelemetryCollector = FakeTelemetry(),
): AndroidPlatformBindings = AndroidPlatformBindings(
    nameCollator = nameCollator,
    storeFaultReporter = storeFaultReporter,
    network = AndroidNetworkBindings(
        exchangeRates = rates,
        makeCurrencyCatalog = { _, _ -> currencies },
        backendAi = backendAi,
    ),
    aiSummary = AndroidAiSummaryBindings(
        generator = aiSummary,
        userCredentials = userCredentials,
    ),
    device = AndroidDeviceBindings(
        preferences = preferences,
        biometrics = biometric,
        calendar = device.calendar,
        environmentEvents = device.environmentEvents,
        calendarReminders = calendar,
        systemSettings = systemSettings,
        telemetry = telemetry,
    ),
)

/** 沒有後端的設定：不送出請求，也不初始化 Firebase */
val emptyBackendSettings: BackendSettings = BackendSettings(
    host = "",
    firebase = FirebaseSettings(projectId = "", projectNumber = "", appId = "", apiKey = ""),
    collectsTelemetry = false,
)

/**
 * 固定的匯率；其他基準幣別的表由新台幣的表換算
 *
 * @property ratesFromTwd 1 新台幣可換多少各幣別
 * @property timestamp 匯率的時間
 * @property source 匯率的來源名稱；`null` 代表後端沒有提供
 * @property failure 不是 `null` 時每次都失敗，可以在途中改變
 * @property gate 每次回覆之前等待的關卡
 */
class FakeExchangeRates(
    private val ratesFromTwd: Map<String, BigDecimal> = defaultRatesFromTwd,
    private val timestamp: Instant = SeedFixtures.NOW,
    private val source: String? = null,
    @Volatile var failure: NetworkFailure? = null,
    private val gate: TestGate = TestGate(),
) : ExchangeRateProvider {

    /** 依序記下每次要求的基準幣別 */
    val requestedBases: List<String>
        get() = requests.toList()

    /** 每次要求的基準幣別 */
    private val requests = CopyOnWriteArrayList<String>()

    /**
     * 等關卡放行，再回覆匯率或失敗
     *
     * @param baseCurrencyCode 基準幣別代碼
     * @return 換算後的匯率表；沒有這個幣別時是業務錯誤
     */
    override suspend fun fetchLatest(baseCurrencyCode: String): ExchangeRateResult {
        requests += baseCurrencyCode
        gate.await()
        failure?.let { return ExchangeRateResult.Failed(it) }
        val baseRate = ratesFromTwd[baseCurrencyCode]
            ?: return ExchangeRateResult.Failed(NetworkFailure.Api("unsupported-base-$baseCurrencyCode"))
        val rates = ratesFromTwd.map { (currencyCode, rate) ->
            ExchangeRate(currencyCode, rate.divide(baseRate, ratePrecision).stripTrailingZeros().toPlainString())
        }
        return ExchangeRateResult.Success(
            ExchangeRateTable(timestamp.toEpochMilliseconds(), baseCurrencyCode, rates, source),
        )
    }

    /** 預設的匯率 */
    companion object {

        /** 和 iOS UI 測試相同的匯率 */
        val defaultRatesFromTwd: Map<String, BigDecimal> = mapOf(
            "TWD" to BigDecimal("1"),
            "KRW" to BigDecimal("43.86"),
            "JPY" to BigDecimal("4.75"),
            "USD" to BigDecimal("0.0308"),
            "CNY" to BigDecimal("0.224"),
            "EUR" to BigDecimal("0.0285"),
        )

        /** 換算的位數，在共用模組讀得回來的 38 位以內 */
        private val ratePrecision = MathContext(34)
    }
}

/**
 * 固定的幣別清單
 *
 * @property codes 快取的幣別代碼；空清單代表還沒取得過
 * @property failure 不是 `null` 時每次刷新都失敗，快取仍照常讀取，可以在途中改變
 * @property gate 每次刷新回覆之前等待的關卡
 */
class FakeCurrencyCatalog(
    private val codes: List<String> = FakeExchangeRates.defaultRatesFromTwd.keys.sorted(),
    @Volatile var failure: NetworkFailure? = null,
    private val gate: TestGate = TestGate(),
) : CurrencyCatalogProvider {

    /**
     * 讀取快取的幣別清單
     *
     * @return 建立時指定的清單
     */
    override suspend fun cachedCodes(): List<String> = codes

    /**
     * 等關卡放行，再回覆快取沒有過期或失敗
     *
     * @param maxAgeSeconds 不使用
     * @return 刷新的結果
     */
    override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult {
        gate.await()
        return failure?.let(CurrencyRefreshResult::NetworkFailed) ?: CurrencyRefreshResult.StillFresh
    }
}

/**
 * 不顯示系統畫面的本機驗證
 *
 * @property kind 裝置支援的生物辨識種類
 * @property canAuthenticate 裝置有沒有設定螢幕鎖定，可以在途中改變
 * @property result 驗證的結果，可以在途中改變
 * @property gate 每次驗證回覆之前等待的關卡
 */
class FakeBiometricAuthenticator(
    private val kind: BiometryKind = BiometryKind.FINGERPRINT,
    @Volatile var canAuthenticate: Boolean = true,
    @Volatile var result: AuthenticationResult = AuthenticationResult.SUCCESS,
    private val gate: TestGate = TestGate(),
) : BiometricAuthenticator {

    /** 依序記下每次驗證的用途 */
    val requestedPurposes: List<BiometricAuthenticationPurpose>
        get() = requests.toList()

    /** 每次驗證的用途 */
    private val requests = CopyOnWriteArrayList<BiometricAuthenticationPurpose>()

    /**
     * 裝置能不能驗證
     *
     * @return 目前的 [canAuthenticate]
     */
    override fun isAvailable(): Boolean = canAuthenticate

    /**
     * 裝置支援的生物辨識種類
     *
     * @return 建立時指定的種類
     */
    override fun biometryKind(): BiometryKind = kind

    /**
     * 等關卡放行，再回覆結果
     *
     * @param purpose 驗證的用途
     * @return 放行當下的 [result]
     */
    override suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult {
        requests += purpose
        gate.await()
        return result
    }
}

/**
 * 只存在記憶體的行事曆提醒
 *
 * @property grantedAccess 詢問之後的權限
 * @param isDetermined 開啟 App 之前是否已經詢問過；沒有時第一次的權限是還沒詢問
 * @property creationFailure 不是 `null` 時建立提醒回覆這個失敗，可以在途中改變
 * @property gate 詢問、建立與移除回覆之前等待的關卡
 */
class FakeCalendarReminders(
    private val grantedAccess: CalendarAccess = CalendarAccess.GRANTED,
    isDetermined: Boolean = true,
    @Volatile var creationFailure: CalendarReminderCreation? = null,
    private val gate: TestGate = TestGate(),
) : CalendarReminderScheduler {

    /** 行事曆裡目前的提醒，以事件識別碼查詢 */
    val reminders: Map<String, CalendarReminder>
        get() = events.toMap()

    /** 詢問過幾次權限，已經允許時也計入 */
    val requestCount: Int
        get() = requests.get()

    /** 目前的權限 */
    @Volatile
    private var currentAccess = if (isDetermined) grantedAccess else CalendarAccess.NOT_DETERMINED

    /** 目前的提醒 */
    private val events = ConcurrentHashMap<String, CalendarReminder>()

    /** 已經建立過幾個提醒，識別碼不重複使用 */
    private val createdCount = AtomicInteger()

    /** 詢問權限的次數 */
    private val requests = AtomicInteger()

    /** 收回權限，例如還原到另一台裝置之後；和正式的實作相同，之後的權限是還沒詢問 */
    fun revokeAccess() {
        currentAccess = CalendarAccess.NOT_DETERMINED
    }

    /**
     * 目前的權限
     *
     * @return 詢問過之後是 [grantedAccess]，[revokeAccess] 之後是還沒詢問
     */
    override fun access(): CalendarAccess = currentAccess

    /**
     * 當作使用者回答了權限的詢問
     *
     * @return 詢問之後的權限
     */
    override suspend fun requestAccess(): CalendarAccess {
        requests.incrementAndGet()
        gate.await()
        currentAccess = grantedAccess
        return grantedAccess
    }

    /**
     * 建立提醒
     *
     * @param reminder 要建立的提醒
     * @return 新的事件識別碼，或 [creationFailure]
     */
    override suspend fun addReminder(reminder: CalendarReminder): CalendarReminderCreation {
        gate.await()
        creationFailure?.let { return it }
        val eventIdentifier = "test-event-${createdCount.incrementAndGet()}"
        events[eventIdentifier] = reminder
        return CalendarReminderCreation.Created(eventIdentifier)
    }

    /**
     * 移除提醒；已經不存在或屬於別的開團時也算成功
     *
     * @param campaignId 事件所屬開團的識別碼
     * @param eventIdentifier 建立時得到的事件識別碼
     * @return 沒有權限時為 `false`，不詢問也不移除
     */
    override suspend fun removeReminder(campaignId: String, eventIdentifier: String): Boolean {
        gate.await()
        if (currentAccess != CalendarAccess.GRANTED) return false
        if (events[eventIdentifier]?.campaignId == campaignId) events.remove(eventIdentifier)
        return true
    }
}

/**
 * 依序送出固定段落的 AI 摘要
 *
 * @property chunks 要送出的段落
 * @property result 全部送出之後的結果，可以在途中改變
 * @property gate 送出第一段之前等待的關卡
 */
class FakeAiSummaryGenerator(
    private val chunks: List<String> = defaultChunks,
    @Volatile var result: AiSummaryResult = AiSummaryResult.Completed,
    private val gate: TestGate = TestGate(),
) : AiSummaryGenerator {

    /** 依序記下每次的請求 */
    val requests: List<AiSummaryRequest>
        get() = received.toList()

    /** 每次的請求 */
    private val received = CopyOnWriteArrayList<AiSummaryRequest>()

    /**
     * 等關卡放行，再送出全部段落
     *
     * @param request 摘要請求
     * @param emitter 接收段落的物件
     * @return 送完當下的 [result]
     */
    override suspend fun generate(request: AiSummaryRequest, emitter: AiSummaryEmitter): AiSummaryResult {
        received += request
        gate.await()
        chunks.forEach(emitter::emit)
        return result
    }

    /**
     * 這個平台能不能產生摘要
     *
     * @return 一律為 `true`
     */
    override fun isAvailable(): Boolean = true

    /** 預設的段落 */
    companion object {

        /** 和 iOS UI 測試相同的摘要 */
        val defaultChunks: List<String> = listOf(
            "## 商品明細總結\n\n",
            "本批訂單以 3C 配件為主，重點如下：\n\n",
            "- **熱門品項**：藍牙耳機 x3、保溫瓶 x2\n",
            "- **金額區間**：單價集中在 NT$300–1,200\n",
        )
    }
}

/**
 * 只存在記憶體的偏好設定；要在重新啟動之後保留時，兩個行程傳入同一個
 *
 * 沒有另外指定時已經選過不同意收集紀錄，開啟 App 才會直接看到一般介面
 *
 * @param initialValues 開啟 App 之前已經保存的值，鍵名使用 `PreferencesCodec` 的常數，值是 `String`、`Boolean` 或 `Double`
 */
class FakePreferences(initialValues: Map<String, Any> = emptyMap()) : PreferenceStorage {

    /** 鍵名與保存的值 */
    private val values = ConcurrentHashMap(
        mapOf<String, Any>(PreferencesCodec.TELEMETRY_CONSENT_KEY to TelemetryConsent.DENIED.storedValue) +
            initialValues,
    )

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有值時為 `null`
     */
    override fun string(key: String): String? = values[key] as? String

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有值時為 `false`
     */
    override fun boolean(key: String): Boolean = values[key] as? Boolean ?: false

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有值時為 0
     */
    override fun double(key: String): Double = values[key] as? Double ?: 0.0

    /**
     * 是否已經保存過值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    override fun hasValue(key: String): Boolean = values.containsKey(key)

    /**
     * 保存字串
     *
     * @param key 鍵名
     * @param value 要保存的字串
     */
    override fun setString(key: String, value: String) {
        values[key] = value
    }

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 要保存的布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        values[key] = value
    }

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 要保存的浮點數
     */
    override fun setDouble(key: String, value: Double) {
        values[key] = value
    }

    /**
     * 測試不會從 App 外面更改偏好，等到被取消
     *
     * @param emitter 接收通知的物件，不使用
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) {
        awaitCancellation()
    }
}

/**
 * 當作使用者已經選過不同意收集紀錄；使用正式的偏好設定時，開啟 App 之前先呼叫
 *
 * @receiver 剛安裝、還沒有任何選擇的偏好設定
 * @return 同一個偏好設定
 */
fun PreferenceStorage.withTelemetryDeclined(): PreferenceStorage = apply {
    setString(PreferencesCodec.TELEMETRY_CONSENT_KEY, TelemetryConsent.DENIED.storedValue)
}

/** 只記下使用者的選擇，不收集任何紀錄 */
class FakeTelemetry : TelemetryCollector {

    /** 依序記下執行期間套用過的選擇 */
    val appliedConsents: List<TelemetryConsent>
        get() = applied.toList()

    /** 套用過的選擇 */
    private val applied = CopyOnWriteArrayList<TelemetryConsent>()

    /**
     * 記下一次套用
     *
     * @param consent 使用者目前的選擇
     */
    override suspend fun applyConsent(consent: TelemetryConsent) {
        applied += consent
    }
}

/** 只記錄有沒有要求開啟系統設定，不離開 App */
class FakeSystemSettings : SystemSettingsOpener {

    /** 要求開啟的次數 */
    val openCount: Int
        get() = requests.get()

    /** 目前的次數 */
    private val requests = AtomicInteger()

    /** 記下一次要求 */
    override fun open() {
        requests.incrementAndGet()
    }
}

/** 只放在記憶體的自填金鑰，不會動到這台裝置真正的安全儲存 */
class FakeUserCredentials : SecureCredentialStorage {

    /** 目前存著的金鑰，以帳號名稱為鍵 */
    val saved = ConcurrentHashMap<String, SecretText>()

    /** 寫入時回報的失敗；`null` 表示成功 */
    @Volatile
    var writeFailure: CredentialStorageFailure? = null

    /**
     * 讀取一把金鑰
     *
     * @param account 帳號名稱
     * @return 目前存著的金鑰
     */
    override suspend fun read(account: String): CredentialReadResult =
        saved[account]?.let { CredentialReadResult.Found(it) } ?: CredentialReadResult.Missing

    /**
     * 儲存一把金鑰
     *
     * @param account 帳號名稱
     * @param credential 要儲存的金鑰
     * @return 成功，或 [writeFailure]
     */
    override suspend fun save(account: String, credential: SecretText): CredentialWriteResult =
        write { saved[account] = credential }

    /**
     * 清除一把金鑰
     *
     * @param account 帳號名稱
     * @return 成功，或 [writeFailure]
     */
    override suspend fun delete(account: String): CredentialWriteResult = write { saved.remove(account) }

    /**
     * 沒有設定失敗時執行寫入
     *
     * @param operation 要執行的寫入
     * @return 成功，或 [writeFailure]
     */
    private fun write(operation: () -> Unit): CredentialWriteResult {
        writeFailure?.let { return CredentialWriteResult.Failed(it) }
        operation()
        return CredentialWriteResult.Succeeded
    }
}

/** 替身後端發放的憑證，不是真正的 token */
val issuedAiCredential: AiCredential =
    AiCredential(AiCredentialType.ACCESS_TOKEN, SecretText("ui-test-stub-token"))

/**
 * 每一個供應商都取得固定的憑證，模型選單有三個模型
 *
 * @property isMenuReachable 是否取得到模型選單，可以在途中改變
 * @property menuGate 每次回覆模型選單之前等待的關卡
 */
class FakeBackendAi(@Volatile var isMenuReachable: Boolean = true, private val menuGate: TestGate = TestGate()) :
    BackendAiService {

    /**
     * 發放固定的憑證
     *
     * @param providerId 不使用
     * @return 一小時內可以使用的文字，不是真正的憑證
     */
    override suspend fun issueCredential(providerId: String): AiCredentialIssueResult {
        val secret = issuedAiCredential.secret
        return AiCredentialIssueResult.Issued(IssuedAiCredential("access_token", secret, expiresAfterSeconds = 3_600))
    }

    /**
     * 回傳固定的模型選單
     *
     * @return 只有 Anthropic，內容和 iOS 的 UI 測試相同；[isMenuReachable] 是 `false` 時連不上後端
     */
    override suspend fun fetchModelMenu(): AiModelMenuResult {
        menuGate.await()
        return if (isMenuReachable) menu else AiModelMenuResult.Failed(NetworkFailure.Transport)
    }

    /** 固定的模型選單 */
    private companion object {

        /** Anthropic 的三個模型，預設是 Sonnet */
        val menu = AiModelMenuResult.Success(
            listOf(
                AiMenuProvider(
                    id = AiSummaryProviderOption.ANTHROPIC.id,
                    defaultModel = "claude-sonnet-5-6",
                    models = listOf(
                        AiMenuModel("claude-haiku-5-5", "Claude Haiku 5.5"),
                        AiMenuModel("claude-sonnet-5-6", "Claude Sonnet 5.6"),
                        AiMenuModel("claude-opus-5-6", "Claude Opus 5.6"),
                    ),
                ),
            ),
        )
    }
}
