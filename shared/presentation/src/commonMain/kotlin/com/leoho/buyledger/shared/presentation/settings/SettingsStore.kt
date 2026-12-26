package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 以保存的設定建立設定頁的 Store，並立刻開始訂閱設定與讀取幣別清單；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param preferencesRepository 讀寫設定
 * @param authenticator 啟用 App 鎖定前的本機驗證
 * @param currencyCatalog 快取的幣別清單
 * @param nameCollator 幣別代碼的排序規則
 * @param authenticationReason 系統驗證對話框顯示的理由，由平台依系統語言提供
 * @param appVersion 平台提供的 App 版本與建置號
 * @param showsMigrationStatusEntry 是否顯示資料遷移狀態頁的入口
 * @return 已經有完整設定的新 Store，用完要呼叫 [Store.close]
 */
public fun makeSettingsStore(
    runtime: StoreRuntime,
    preferencesRepository: PreferencesRepository,
    authenticator: BiometricAuthenticator,
    currencyCatalog: CurrencyCatalogProvider,
    nameCollator: NameCollator,
    authenticationReason: String,
    appVersion: String,
    showsMigrationStatusEntry: Boolean,
): Store<SettingsState, SettingsIntent, SettingsOutput> {
    val reducer = SettingsReducer(
        preferencesRepository = preferencesRepository,
        authenticator = authenticator,
        currencyCatalog = currencyCatalog,
        nameCollator = nameCollator,
        authenticationReason = authenticationReason,
        appVersion = appVersion,
        showsMigrationStatusEntry = showsMigrationStatusEntry,
    )
    return Store(reducer, runtime).also { it.send(Started) }
}
