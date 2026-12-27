package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立 App 層級的 Store，並立刻開始啟動準備；在主執行緒呼叫
 *
 * 一個行程只建立一次，所有視窗共用，存活到行程結束。建立後平台要送一次目前的場景階段
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param preparer 平台的啟動準備
 * @param preferencesRepository 讀取保存的設定，並保存同意頁的選擇
 * @param authenticator 解鎖時的本機驗證
 * @param currencyCatalog 資料可以使用之後更新的幣別清單快取
 * @param telemetryCollector 平台收集紀錄的功能；啟動時由平台自己依保存的選擇設定
 * @param reloadFailedReads 讓之前讀取失敗的帳本查詢再讀一次；只在資料可以使用之後呼叫
 * @return 啟用 App 鎖定時一開始就鎖住的新 Store
 */
public fun makeAppSessionStore(
    runtime: StoreRuntime,
    preparer: AppLaunchPreparer,
    preferencesRepository: PreferencesRepository,
    authenticator: BiometricAuthenticator,
    currencyCatalog: CurrencyCatalogProvider,
    telemetryCollector: TelemetryCollector,
    reloadFailedReads: () -> Unit,
): Store<AppSessionState, AppSessionIntent, AppSessionOutput> {
    val reducer = AppSessionReducer(
        preparer = preparer,
        preferencesRepository = preferencesRepository,
        authenticator = authenticator,
        currencyCatalog = currencyCatalog,
        telemetryCollector = telemetryCollector,
        lateFailureCounts = runtime.lateFailureCount,
        reloadFailedReads = reloadFailedReads,
    )
    return Store(reducer, runtime).also { it.send(Started) }
}
