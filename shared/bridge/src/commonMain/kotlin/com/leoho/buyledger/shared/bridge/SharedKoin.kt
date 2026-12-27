package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.job
import kotlinx.coroutines.withContext
import org.koin.core.Koin
import org.koin.core.context.startKoin
import org.koin.core.error.KoinApplicationAlreadyStartedException
import org.koin.core.module.Module
import org.koin.dsl.koinApplication

/**
 * 兩個平台共用的模組清單；之後新增的共用模組都加在這裡
 *
 * Koin 的單例存在 `Module` 裡，每個容器要用新建立的模組，才不會共用同一批物件
 *
 * @param configuration 由平台決定的設定
 * @return 新建立的基礎、資料庫與畫面模組，不含各平台自己的綁定
 */
internal fun sharedModules(configuration: SharedConfiguration): List<Module> = listOf(
    coreModule(configuration.clockEpochMillis),
    dataModule(configuration.toStorageLocation()),
    presentationModule(),
)

/**
 * 建立 App 用的全域容器
 *
 * @param configuration 由平台決定的設定
 * @param platformModules 各平台自己的綁定
 * @return 是否由這次呼叫建立；已經建立過時不重建，沿用原本的容器與設定
 */
internal fun startSharedKoin(configuration: SharedConfiguration, platformModules: List<Module>): SharedStartResult =
    try {
        startKoin { modules(sharedModules(configuration) + platformModules) }
        SharedStartResult.STARTED
    } catch (_: KoinApplicationAlreadyStartedException) {
        SharedStartResult.ALREADY_STARTED
    }

/**
 * 建立不影響全域容器的獨立容器，供測試使用
 *
 * @param configuration 由平台決定的設定
 * @param platformModules 各平台自己的綁定
 * @return 新建立的容器
 */
internal fun makeIsolatedKoin(configuration: SharedConfiguration, platformModules: List<Module>): Koin =
    koinApplication { modules(sharedModules(configuration) + platformModules) }.koin

/**
 * 等畫面的 Store 啟動的寫入結束、停止帳本查詢的讀取與背景工作，再關閉資料庫連線，之後的讀寫都失敗
 *
 * 呼叫端被取消時也會做完才返回，否則接著刪除的目錄還在使用；所以寫入一直不結束時會一直等待
 */
internal suspend fun Koin.closeSharedObjects() {
    withContext(NonCancellable) {
        get<StoreRuntime>().waitForCommits()
        // 關閉連線會讓變更序號前進，查詢先停下來才不會再讀一次
        get<CoroutineScope>(environmentScope).coroutineContext.job.cancelAndJoin()
        get<DatabaseHandle>().close()
    }
}
