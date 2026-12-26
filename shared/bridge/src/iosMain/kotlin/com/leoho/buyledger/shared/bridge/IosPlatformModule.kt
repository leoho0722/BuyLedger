package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvents
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BuiltInCredentialReader
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.WriteBackPolicy
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.makeStoreRuntime
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * iOS 自己的綁定，全域容器與測試環境共用
 *
 * @param writeBackPolicy 帳本的寫入是否要寫回 SwiftData
 * @param bindings 由 App 實作的平台功能
 * @return 註冊 [writeBackPolicy]、[NameCollator]、[DriverFactory]、[StoreRuntime] 與 [bindings] 每一個能力單例的模組
 */
@OptIn(LedgerAssemblyApi::class)
internal fun iosPlatformModule(writeBackPolicy: WriteBackPolicy, bindings: IosPlatformBindings): Module = module {
    single { writeBackPolicy }
    single<NameCollator> { LocalizedStandardNameCollator() }
    single<DriverFactory> { NativeDriverFactory() }
    single<StoreFaultReporter> { bindings.storeFaultReporter }
    single<ExchangeRateProvider> { bindings.network.exchangeRates }
    single<CurrencyCatalogProvider> { bindings.network.currencyCatalog }
    single<BackendAiService> { bindings.network.backendAi }
    single<AiSummaryGenerator> { bindings.aiSummary.generator }
    single<BuiltInCredentialReader> { bindings.aiSummary.credentialReader }
    single<PreferenceStorage> { bindings.device.preferences }
    single<BiometricAuthenticator> { bindings.device.biometrics }
    single<LedgerCalendarSource> { bindings.device.calendar }
    single<AppEnvironmentEvents> { bindings.device.environmentEvents }
    single<CalendarReminderScheduler> { bindings.device.calendarReminders }
    single<SystemSettingsOpener> { bindings.device.systemSettings }
    // 建立容器時就建立，主執行緒派送器不符合要求時在啟動時失敗，而不是開第一個畫面時
    single<StoreRuntime>(createdAtStart = true) { makeStoreRuntime(faultReporter = get()) }
}
