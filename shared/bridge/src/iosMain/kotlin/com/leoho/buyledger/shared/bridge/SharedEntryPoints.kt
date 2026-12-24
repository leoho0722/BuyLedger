package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.migration.SharedFindingCode
import org.koin.core.component.KoinComponent
import org.koin.core.module.Module

/** App 啟動時建立全域容器；同一個行程只能成功一次 */
public fun initKoin(configuration: SharedConfiguration): SharedStartResult =
    startSharedKoin(configuration, platformModules = iosModules())

/** App 使用的共用物件；要先呼叫 `initKoin` */
public fun appSharedEnvironment(): SharedEnvironment = SharedEnvironment(AppContainer.getKoin())

/** 建立一組獨立的共用物件，和 App 使用的那一組互不影響 */
public fun makeSharedEnvironment(configuration: SharedConfiguration): SharedEnvironment =
    SharedEnvironment(makeIsolatedKoin(configuration, platformModules = iosModules()))

/** 共用模組自己會寫進問題紀錄的代碼，平台要為每一個準備說明 */
public fun sharedFindingCodes(): List<String> = SharedFindingCode.entries.map { it.code }

/** 只有 iOS 使用的模組；全域容器與獨立環境要相同 */
private fun iosModules(): List<Module> = listOf(iosPlatformModule(), ledgerModule(), migrationModule())

/** 從全域容器取用物件，讓容器的型別不出現在公開介面 */
private object AppContainer : KoinComponent
