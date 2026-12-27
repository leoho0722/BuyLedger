package com.leoho.buyledger.shared.bridge

import android.content.Context
import org.koin.core.component.KoinComponent
import org.koin.core.module.Module

/**
 * App 啟動時建立全域容器；同一個行程只能成功一次
 *
 * 只建立物件，不開啟資料庫
 *
 * @param context 任何一個 context；容器只保存它的 application context
 * @param configuration 由平台決定的設定
 * @param bindings 由 App 實作的平台功能
 * @return 是否由這次呼叫建立；已經建立過時不重建，沿用原本的容器、設定與平台功能
 */
public fun startSharedKoin(
    context: Context,
    configuration: SharedConfiguration,
    bindings: AndroidPlatformBindings,
): SharedStartResult = startSharedKoin(
    configuration,
    platformModules = androidModules(context, configuration, bindings),
)

/**
 * App 使用的共用物件；要先呼叫 [startSharedKoin]
 *
 * @return 從全域容器取用物件的環境
 * @throws IllegalStateException 還沒有呼叫 [startSharedKoin] 時
 */
public fun appSharedEnvironment(): AndroidSharedEnvironment = AndroidSharedEnvironment(AppContainer.getKoin())

/**
 * 建立一組獨立的共用物件，和 App 使用的那一組互不影響，供測試使用
 *
 * @param context 任何一個 context；容器只保存它的 application context
 * @param configuration 由平台決定的設定，每個環境用自己的資料庫目錄
 * @param bindings 平台功能；測試以 `copy` 換掉其中幾個
 * @return 有自己容器的新環境
 */
@SharedTestingApi
public fun makeSharedEnvironment(
    context: Context,
    configuration: SharedConfiguration,
    bindings: AndroidPlatformBindings,
): AndroidSharedEnvironment = AndroidSharedEnvironment(
    makeIsolatedKoin(configuration, platformModules = androidModules(context, configuration, bindings)),
)

/**
 * 只有 Android 使用的模組，全域容器與獨立環境相同
 *
 * @param context 任何一個 context；容器只保存它的 application context
 * @param configuration 由平台決定的設定
 * @param bindings 由 App 實作的平台功能
 * @return 新建立的平台綁定，加上建在平台能力之上的模組
 */
internal fun androidModules(
    context: Context,
    configuration: SharedConfiguration,
    bindings: AndroidPlatformBindings,
): List<Module> = listOf(androidPlatformModule(context, bindings), capabilityModule(configuration))

/** 從全域容器取用物件 */
private object AppContainer : KoinComponent
