package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LaunchFailure
import com.leoho.buyledger.shared.migration.SharedFindingCode
import org.koin.core.module.Module
import org.koin.mp.KoinPlatform

/**
 * App 啟動時建立全域容器；同一個行程只能成功一次
 *
 * @param configuration 由平台決定的設定
 * @param bindings 由 App 實作的平台功能
 * @return 是否由這次呼叫建立；已經建立過時不重建，沿用原本的容器、設定與平台功能
 */
public fun initKoin(configuration: SharedConfiguration, bindings: IosPlatformBindings): SharedStartResult =
    startSharedKoin(configuration, platformModules = iosModules(configuration, bindings))

/**
 * App 使用的共用物件；要先呼叫 `initKoin`
 *
 * @return 從全域容器取用物件的環境
 * @throws IllegalStateException 還沒有呼叫 [initKoin] 時
 */
public fun appSharedEnvironment(): SharedEnvironment = SharedEnvironment(KoinPlatform.getKoin())

/**
 * 建立一組獨立的共用物件，和 App 使用的那一組互不影響
 *
 * @param configuration 由平台決定的設定
 * @param bindings 由呼叫端實作的平台功能，不和其他環境共用
 * @return 有自己容器的新環境
 */
public fun makeSharedEnvironment(
    configuration: SharedConfiguration,
    bindings: IosPlatformBindings,
): SharedEnvironment = SharedEnvironment(makeIsolatedKoin(configuration, iosModules(configuration, bindings)))

/**
 * 解讀帳本不能使用的原因，供阻擋畫面顯示
 *
 * @param explanation [LaunchFailure.encode] 的結果
 * @return 原本的內容；字串不是由 [LaunchFailure.encode] 產生時為 `null`
 */
public fun decodeLaunchFailure(explanation: String): LaunchFailure? = LaunchFailure.decode(explanation)

/**
 * 共用模組自己會寫進問題紀錄的代碼，平台要為每一個準備說明
 *
 * @return 全部代碼，依 [SharedFindingCode] 的宣告順序
 */
public fun sharedFindingCodes(): List<String> = SharedFindingCode.entries.map { it.code }

/**
 * 只有 iOS 使用的模組；全域容器與獨立環境要相同
 *
 * @param configuration 由平台決定的設定
 * @param bindings 由 App 實作的平台功能
 * @return 新建立的平台、能力、帳本與遷移模組
 */
private fun iosModules(configuration: SharedConfiguration, bindings: IosPlatformBindings): List<Module> =
    listOf(iosPlatformModule(bindings), capabilityModule(configuration), ledgerModule(), migrationModule())
