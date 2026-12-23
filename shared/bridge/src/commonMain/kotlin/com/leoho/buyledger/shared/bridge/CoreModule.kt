package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.IdGenerator
import kotlin.time.Clock
import kotlin.uuid.Uuid
import org.koin.core.module.Module
import org.koin.dsl.module

/** 兩個平台都需要的基礎依賴；系統時間與隨機識別碼只在這裡取得 */
internal fun coreModule(): Module = module {
    single<Clock> { Clock.System }
    single<IdGenerator> { IdGenerator { Uuid.random().toHexDashString().uppercase() } }
}
