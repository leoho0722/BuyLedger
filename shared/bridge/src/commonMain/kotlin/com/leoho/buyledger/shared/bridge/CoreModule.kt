package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.IdGenerator
import kotlin.time.Clock
import kotlin.time.Instant
import kotlin.uuid.Uuid
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import org.koin.core.module.Module
import org.koin.core.qualifier.named
import org.koin.dsl.module

/** 和環境同壽命的背景工作執行的範圍，例如帳本查詢的讀取；`SharedEnvironment.close()` 以它停止這些工作 */
internal val environmentScope = named("environmentScope")

/**
 * 兩個平台都需要的基礎依賴；系統時間與隨機識別碼只在這裡取得
 *
 * @param clockEpochMillis 固定的現在時間 (Unix 毫秒)；`null` 時使用系統時間
 * @return 註冊 [Clock]、[IdGenerator] 與 [environmentScope] 單例的模組
 */
internal fun coreModule(clockEpochMillis: Long?): Module = module {
    single<Clock> {
        if (clockEpochMillis == null) {
            WholeMillisecondClock(Clock.System)
        } else {
            FixedClock(Instant.fromEpochMilliseconds(clockEpochMillis))
        }
    }
    single<CoroutineScope>(environmentScope) { CoroutineScope(SupervisorJob() + Dispatchers.Default) }
    single<IdGenerator> { IdGenerator { Uuid.random().toHexDashString().uppercase() } }
}

/**
 * 把 [source] 的時間捨去到整毫秒
 *
 * 資料庫只存到毫秒，保留更細的部分時，寫入後讀回的時間會和記憶體中的值不相等
 *
 * @property source 提供原始時間的時鐘
 */
private class WholeMillisecondClock(private val source: Clock) : Clock {
    /**
     * 讀取 [source] 目前的時間
     *
     * @return 捨去毫秒以下部分的現在時間
     */
    override fun now(): Instant = Instant.fromEpochMilliseconds(source.now().toEpochMilliseconds())
}

/**
 * 永遠回傳同一個時間的 `Clock`
 *
 * @property instant 固定的現在時間
 */
private class FixedClock(private val instant: Instant) : Clock {
    /**
     * 讀取固定的時間
     *
     * @return [instant]，不隨時間前進
     */
    override fun now(): Instant = instant
}
