package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionOutput
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.shared.presentation.session.makeAppSessionStore
import org.koin.core.Koin

/**
 * 建立 App 層級的 Store
 *
 * @param preparer 平台的啟動準備；依賴容器建立之後才有的帳本，所以由呼叫端傳入
 * @return 已經開始啟動準備的新 Store
 */
internal fun Koin.buildAppSessionStore(
    preparer: AppLaunchPreparer,
): Store<AppSessionState, AppSessionIntent, AppSessionOutput> =
    makeAppSessionStore(
        runtime = get(),
        preparer = preparer,
        preferencesRepository = get(),
        authenticator = get(),
        currencyCatalog = get(),
        telemetryCollector = get(),
        // 呼叫時才取得：建立查詢會開啟資料庫，啟動準備結束之前不可以
        reloadFailedReads = { get<LedgerQueries>().reloadAfterFailures() },
    )
