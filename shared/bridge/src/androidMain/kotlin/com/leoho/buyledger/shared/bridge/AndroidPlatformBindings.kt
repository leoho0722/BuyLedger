package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvents
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CurrencyMetadataRepository
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import kotlin.time.Clock

/**
 * 由 Android App 實作、建立容器時交給共用模組的平台功能
 *
 * 每個能力一個欄位，少交一個就不能編譯；同一種型別有兩個實例時各用一個欄位。資料庫比容器晚開啟，所以實作不可以依賴帳本
 *
 * @property nameCollator 依使用者的語言排序名稱
 * @property storeFaultReporter 記錄畫面 Store 的錯誤
 * @property network 需要網路的能力
 * @property aiSummary 產生 AI 摘要，以及保存使用者自己的金鑰的能力
 * @property device 裝置與 App 執行環境的能力
 */
public data class AndroidPlatformBindings(
    public val nameCollator: NameCollator,
    public val storeFaultReporter: StoreFaultReporter,
    public val network: AndroidNetworkBindings,
    public val aiSummary: AndroidAiSummaryBindings,
    public val device: AndroidDeviceBindings,
)

/**
 * 需要網路的能力；App 以 [makeBackendNetworkBindings] 建立，測試直接給替身
 *
 * @property exchangeRates 取得匯率表
 * @property makeCurrencyCatalog 以容器的快取與時鐘建立幣別清單的能力，容器只呼叫一次
 * @property backendAi 向後端取得 AI 摘要的憑證與模型選單
 */
public data class AndroidNetworkBindings(
    public val exchangeRates: ExchangeRateProvider,
    public val makeCurrencyCatalog: (CurrencyMetadataRepository, Clock) -> CurrencyCatalogProvider,
    public val backendAi: BackendAiService,
)

/**
 * 產生 AI 摘要，以及保存使用者自己的金鑰的能力
 *
 * @property generator 向供應商要求摘要
 * @property userCredentials 保存使用者自填金鑰的安全儲存
 */
public data class AndroidAiSummaryBindings(
    public val generator: AiSummaryGenerator,
    public val userCredentials: SecureCredentialStorage,
)

/**
 * 裝置與 App 執行環境的能力
 *
 * @property preferences 偏好設定的鍵值儲存
 * @property biometrics 本機身分驗證
 * @property calendar 目前的時區與週起始日
 * @property environmentEvents 回到前景與重大時間變更
 * @property calendarReminders 在系統行事曆建立與移除提醒
 * @property systemSettings 開啟本 App 的系統設定頁
 * @property telemetry 收集使用情形、當機與執行速度的紀錄
 */
public data class AndroidDeviceBindings(
    public val preferences: PreferenceStorage,
    public val biometrics: BiometricAuthenticator,
    public val calendar: LedgerCalendarSource,
    public val environmentEvents: AppEnvironmentEvents,
    public val calendarReminders: CalendarReminderScheduler,
    public val systemSettings: SystemSettingsOpener,
    public val telemetry: TelemetryCollector,
)
