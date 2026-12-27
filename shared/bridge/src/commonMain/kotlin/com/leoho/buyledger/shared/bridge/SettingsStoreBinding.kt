package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.shared.presentation.settings.makeSettingsStore
import org.koin.core.Koin

/**
 * 建立設定頁的 Store
 *
 * @param appVersion App 的版本與建置號
 * @param legacyData 舊版資料的狀態
 * @return 已經有完整設定的新 Store
 */
internal fun Koin.buildSettingsStore(
    appVersion: String,
    legacyData: LegacyDataState,
): Store<SettingsState, SettingsIntent, SettingsOutput> =
    makeSettingsStore(
        runtime = get(),
        preferencesRepository = get(),
        authenticator = get(),
        currencyCatalog = get(),
        nameCollator = get(),
        menus = get(),
        selection = get(),
        userCredentials = get(),
        appVersion = appVersion,
        legacyData = legacyData,
    )
