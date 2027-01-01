package com.leoho.buyledger.shared.bridge

import android.content.Context
import android.content.ContextWrapper
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlinx.coroutines.CoroutineDispatcher
import org.koin.core.module.Module
import org.koin.dsl.module

/** 只回答 application context 的替身；測試沒有裝置，資料庫不開啟，不會用到其他功能 */
internal class HostContext : ContextWrapper(null) {

    /**
     * 自己就是 application context
     *
     * @return 這個物件
     */
    override fun getApplicationContext(): Context = this
}

/**
 * 以正式的平台綁定建立一組獨立的共用物件，平台功能都是替身
 *
 * 電腦上沒有 Android 的主執行緒，所以 Store 的執行環境換成使用 [dispatcher] 的
 *
 * @param dispatcher Store 的兩個派送器都使用它，要會先排隊再執行
 * @param configuration 資料庫與照片的位置，以及固定的現在時間
 * @param bindings 平台功能，預設全部是替身
 * @return 有自己容器的新環境
 */
internal fun makeHostEnvironment(
    dispatcher: CoroutineDispatcher,
    configuration: SharedConfiguration = makeConfiguration(),
    bindings: AndroidPlatformBindings = makeHostBindings(),
): AndroidSharedEnvironment = AndroidSharedEnvironment(
    makeIsolatedKoin(
        configuration,
        // 後註冊的取代前面的
        platformModules = androidModules(HostContext(), configuration, bindings) + makeHostRuntimeModule(dispatcher),
    ),
)

/**
 * 每個功能都是替身的平台功能
 *
 * @param capabilities 全部能力的實作
 * @return 以 [capabilities] 組成、依字元編碼排序名稱、不記錄錯誤的平台功能
 */
internal fun makeHostBindings(capabilities: TestCapabilities = TestCapabilities()): AndroidPlatformBindings =
    AndroidPlatformBindings(
        nameCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) },
        storeFaultReporter = IgnoringFaultReporter(),
        network = AndroidNetworkBindings(
            exchangeRates = capabilities,
            makeCurrencyCatalog = { _, _ -> capabilities },
            backendAI = capabilities,
        ),
        aiSummary = AndroidAISummaryBindings(
            generator = capabilities,
            userCredentials = TestSecureCredentialStorage(),
        ),
        device = AndroidDeviceBindings(
            preferences = capabilities,
            biometrics = capabilities,
            calendar = capabilities,
            environmentEvents = capabilities,
            calendarReminders = capabilities,
            systemSettings = capabilities,
            telemetry = capabilities,
        ),
    )

/**
 * 不需要 Android 主執行緒的 Store 執行環境
 *
 * @param dispatcher 兩個派送器都使用它，要會先排隊再執行
 * @return 註冊 [StoreRuntime] 單例的模組
 */
private fun makeHostRuntimeModule(dispatcher: CoroutineDispatcher): Module = module {
    single<StoreRuntime>(createdAtStart = true) {
        StoreRuntime(
            mainDispatcher = dispatcher,
            computeDispatcher = dispatcher,
            isMainThread = { true },
            faultReporter = get(),
        )
    }
}

/** 不記錄錯誤：資料庫沒有開啟，讀取失敗是預期的結果 */
private class IgnoringFaultReporter : StoreFaultReporter {

    /**
     * 不做事
     *
     * @param kind 不使用
     * @param detail 不使用
     */
    override fun report(kind: StoreFaultKind, detail: String) = Unit
}
