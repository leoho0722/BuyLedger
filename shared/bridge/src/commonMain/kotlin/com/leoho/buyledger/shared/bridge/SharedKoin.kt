package com.leoho.buyledger.shared.bridge

import kotlin.time.Clock
import kotlin.time.Instant
import org.koin.core.Koin
import org.koin.core.context.startKoin
import org.koin.core.error.KoinApplicationAlreadyStartedException
import org.koin.core.module.Module
import org.koin.dsl.koinApplication
import org.koin.dsl.module

/**
 * 兩個平台共用的模組清單；之後新增的共用模組都加在這裡
 *
 * Koin 的單例存在 `Module` 裡，每個容器要用新建立的模組，才不會共用同一批物件
 */
internal fun sharedModules(): List<Module> = listOf(coreModule())

/**
 * 建立 App 用的全域容器
 *
 * @param platformModules 各平台自己的綁定
 * @return 是否由這次呼叫建立；已經建立過時不重建，沿用原本的容器
 */
internal fun startSharedKoin(platformModules: List<Module>): SharedStartResult =
    try {
        startKoin { modules(sharedModules() + platformModules) }
        SharedStartResult.STARTED
    } catch (_: KoinApplicationAlreadyStartedException) {
        SharedStartResult.ALREADY_STARTED
    }

/**
 * 建立不影響全域容器的獨立容器，供測試使用
 *
 * @param platformModules 各平台自己的綁定
 * @param clockEpochMillis 固定的現在時間 (Unix 毫秒)；`null` 時使用系統時間
 */
internal fun makeIsolatedKoin(platformModules: List<Module>, clockEpochMillis: Long?): Koin {
    val overrides = clockEpochMillis?.let { epochMillis ->
        val instant = Instant.fromEpochMilliseconds(epochMillis)
        module { single<Clock> { FixedClock(instant) } }
    }
    return koinApplication {
        modules(sharedModules() + platformModules + listOfNotNull(overrides))
    }.koin
}

/** 永遠回傳同一個時間的 `Clock` */
private class FixedClock(private val instant: Instant) : Clock {
    override fun now(): Instant = instant
}
