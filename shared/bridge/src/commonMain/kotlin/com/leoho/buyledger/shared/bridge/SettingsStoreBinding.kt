package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.shared.presentation.settings.makeSettingsStore
import org.koin.core.Koin

/**
 * 建立設定頁的 Store
 *
 * @param authenticationReason 系統驗證對話框顯示的理由
 * @param appVersion App 的版本與建置號
 * @param showsMigrationStatusEntry 是否顯示資料遷移狀態頁的入口
 * @return 已經有完整設定的新 Store
 */
internal fun Koin.buildSettingsStore(
    authenticationReason: String,
    appVersion: String,
    showsMigrationStatusEntry: Boolean,
): Store<SettingsState, SettingsIntent, SettingsOutput> =
    makeSettingsStore(
        runtime = get(),
        preferencesRepository = get(),
        authenticator = get(),
        currencyCatalog = get(),
        nameCollator = get(),
        authenticationReason = authenticationReason,
        appVersion = appVersion,
        showsMigrationStatusEntry = showsMigrationStatusEntry,
    )
