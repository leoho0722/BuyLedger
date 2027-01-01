package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter

/** 記下收到的錯誤種類，供測試比對 */
internal class RecordingStoreFaultReporter : StoreFaultReporter {

    /** 依收到順序記下的種類 */
    val kinds = mutableListOf<StoreFaultKind>()

    /**
     * 記下錯誤的種類
     *
     * @param kind 錯誤的種類
     * @param detail 不使用
     */
    override fun report(kind: StoreFaultKind, detail: String) {
        kinds.add(kind)
    }
}

/**
 * 測試用的平台功能
 *
 * @param reporter 收錯誤回報的物件
 * @param capabilities 全部能力的實作
 * @return 以 [reporter] 與 [capabilities] 組成的平台功能
 */
internal fun makeBindings(
    reporter: StoreFaultReporter = RecordingStoreFaultReporter(),
    capabilities: MockCapabilities = MockCapabilities(),
): IosPlatformBindings = IosPlatformBindings(
    storeFaultReporter = reporter,
    network = IosNetworkBindings(
        exchangeRates = capabilities,
        currencyCatalog = capabilities,
        backendAI = capabilities,
    ),
    aiSummary = IosAISummaryBindings(
        generator = capabilities,
        userCredentials = MockSecureCredentialStorage(),
    ),
    device = IosDeviceBindings(
        preferences = capabilities,
        biometrics = capabilities,
        calendar = capabilities,
        environmentEvents = capabilities,
        calendarReminders = capabilities,
        systemSettings = capabilities,
        telemetry = capabilities,
    ),
)
