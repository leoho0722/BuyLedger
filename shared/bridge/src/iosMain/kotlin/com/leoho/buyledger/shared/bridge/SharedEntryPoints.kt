package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import kotlin.time.Clock
import org.koin.core.component.KoinComponent
import org.koin.core.component.get

/** App 啟動時建立全域容器；同一個行程只能成功一次 */
public fun initKoin(): SharedStartResult = startSharedKoin(platformModules = emptyList())

/** 取得全域容器的時鐘；要先呼叫 `initKoin` */
public fun sharedClock(): Clock = AppContainer.get()

/**
 * 建立一組獨立的共用物件，和全域容器互不影響
 *
 * @param clockEpochMillis 固定的現在時間 (Unix 毫秒)；`null` 時使用系統時間
 */
public fun makeSharedEnvironment(clockEpochMillis: Long?): SharedEnvironment =
    SharedEnvironment(makeIsolatedKoin(platformModules = emptyList(), clockEpochMillis = clockEpochMillis))

/** 把十進位字串寫成正規化字串；不是完整的十進位數字時回傳 `null` */
public fun normalizeDecimalString(value: String): String? =
    CanonicalDecimal.parse(value)?.let(CanonicalDecimal::format)

/** 從全域容器取用物件，讓容器的型別不出現在公開介面 */
private object AppContainer : KoinComponent
