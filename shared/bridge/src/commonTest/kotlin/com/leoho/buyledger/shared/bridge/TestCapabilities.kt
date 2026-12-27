package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AiCredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AiMenuModel
import com.leoho.buyledger.shared.capabilities.AiMenuProvider
import com.leoho.buyledger.shared.capabilities.AiModelMenuResult
import com.leoho.buyledger.shared.capabilities.AiSummaryEmitter
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventEmitter
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvents
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import kotlinx.coroutines.awaitCancellation
import org.koin.core.module.Module
import org.koin.dsl.module

/** 測試組裝用的全部平台能力：內容固定，觀察型的能力不送出事件而且等到取消才返回 */
internal class TestCapabilities :
    ExchangeRateProvider,
    CurrencyCatalogProvider,
    BackendAiService,
    AiSummaryGenerator,
    PreferenceStorage,
    BiometricAuthenticator,
    LedgerCalendarSource,
    AppEnvironmentEvents,
    CalendarReminderScheduler,
    SystemSettingsOpener,
    TelemetryCollector {

    /** 保存過的偏好設定 */
    private val preferences = mutableMapOf<String, Any>()

    /**
     * 固定回傳沒有匯率的表
     *
     * @param baseCurrencyCode 基準幣別
     * @return 以 [baseCurrencyCode] 為基準、沒有任何匯率的表
     */
    override suspend fun fetchLatest(baseCurrencyCode: String): ExchangeRateResult =
        ExchangeRateResult.Success(
            ExchangeRateTable(timestampEpochMillis = 0, baseCurrencyCode, rates = emptyList(), source = null),
        )

    /**
     * 固定的幣別清單
     *
     * @return 只有日圓
     */
    override suspend fun cachedCodes(): List<String> = listOf("JPY")

    /**
     * 固定回報快取還沒過期
     *
     * @param maxAgeSeconds 快取的期限秒數
     * @return [CurrencyRefreshResult.StillFresh]
     */
    override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult = CurrencyRefreshResult.StillFresh

    /**
     * 固定回報後端不再提供
     *
     * @param providerId 不使用
     * @return [AiCredentialIssueResult.NotOffered]
     */
    override suspend fun issueCredential(providerId: String): AiCredentialIssueResult =
        AiCredentialIssueResult.NotOffered

    /**
     * 固定回傳只有一個模型的選單
     *
     * @return 供應商是 `anthropic` 的選單
     */
    override suspend fun fetchModelMenu(): AiModelMenuResult = AiModelMenuResult.Success(
        listOf(AiMenuProvider("anthropic", "example-model", listOf(AiMenuModel("example-model", "Example")))),
    )

    /**
     * 不送出片段就完成
     *
     * @param request 摘要請求
     * @param emitter 不使用
     * @return [AiSummaryResult.Completed]
     */
    override suspend fun generate(request: AiSummaryRequest, emitter: AiSummaryEmitter): AiSummaryResult =
        AiSummaryResult.Completed

    /**
     * 摘要與本機驗證都可以使用
     *
     * @return 固定為 `true`
     */
    override fun isAvailable(): Boolean = true

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有時為 `null`
     */
    override fun string(key: String): String? = preferences[key] as? String

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有時為 `false`
     */
    override fun boolean(key: String): Boolean = preferences[key] as? Boolean ?: false

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有時為 0
     */
    override fun double(key: String): Double = preferences[key] as? Double ?: 0.0

    /**
     * 是否有值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    override fun hasValue(key: String): Boolean = key in preferences

    /**
     * 保存字串
     *
     * @param key 鍵名
     * @param value 字串
     */
    override fun setString(key: String, value: String) {
        preferences[key] = value
    }

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        preferences[key] = value
    }

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 浮點數
     */
    override fun setDouble(key: String, value: Double) {
        preferences[key] = value
    }

    /**
     * 不回報變更，等到取消
     *
     * @param emitter 不使用
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) {
        awaitCancellation()
    }

    /**
     * 固定沒有生物辨識
     *
     * @return [BiometryKind.UNAVAILABLE]
     */
    override fun biometryKind(): BiometryKind = BiometryKind.UNAVAILABLE

    /**
     * 固定驗證成功
     *
     * @param purpose 驗證的用途
     * @return [AuthenticationResult.SUCCESS]
     */
    override suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult =
        AuthenticationResult.SUCCESS

    /**
     * 固定的曆法設定
     *
     * @return 台北時區，星期日是一週的第一天
     */
    override fun current(): LedgerCalendarSettings = LedgerCalendarSettings("Asia/Taipei", firstWeekday = 1)

    /**
     * 不送出事件，等到取消
     *
     * @param emitter 不使用
     */
    override suspend fun observe(emitter: AppEnvironmentEventEmitter) {
        awaitCancellation()
    }

    /**
     * 固定已經授權
     *
     * @return [CalendarAccess.GRANTED]
     */
    override fun access(): CalendarAccess = CalendarAccess.GRANTED

    /**
     * 固定授權
     *
     * @return [CalendarAccess.GRANTED]
     */
    override suspend fun requestAccess(): CalendarAccess = CalendarAccess.GRANTED

    /**
     * 固定回報建立成功
     *
     * @param reminder 不使用
     * @return 識別碼固定的 [CalendarReminderCreation.Created]
     */
    override suspend fun addReminder(reminder: CalendarReminder): CalendarReminderCreation =
        CalendarReminderCreation.Created("test-event")

    /**
     * 固定回報移除成功
     *
     * @param campaignId 不使用
     * @param eventIdentifier 不使用
     * @return 固定為 `true`
     */
    override suspend fun removeReminder(campaignId: String, eventIdentifier: String): Boolean = true

    /** 不開啟任何畫面 */
    override fun open() = Unit

    /**
     * 沒有要套用的內容
     *
     * @param consent 不使用
     */
    override suspend fun applyConsent(consent: TelemetryConsent) = Unit
}

/**
 * 註冊每一個平台能力，讓 [capabilityModule] 可以加入
 *
 * @param capabilities 全部能力的實作
 * @return 每個能力都是 [capabilities] 的模組
 */
internal fun makeCapabilityBindings(capabilities: TestCapabilities = TestCapabilities()): Module = module {
    single<ExchangeRateProvider> { capabilities }
    single<CurrencyCatalogProvider> { capabilities }
    single<BackendAiService> { capabilities }
    single<AiSummaryGenerator> { capabilities }
    single<SecureCredentialStorage> { TestSecureCredentialStorage() }
    single<PreferenceStorage> { capabilities }
    single<BiometricAuthenticator> { capabilities }
    single<LedgerCalendarSource> { capabilities }
    single<AppEnvironmentEvents> { capabilities }
    single<CalendarReminderScheduler> { capabilities }
    single<SystemSettingsOpener> { capabilities }
    single<TelemetryCollector> { capabilities }
}
