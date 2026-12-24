package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.migration.LedgerReset
import com.leoho.buyledger.shared.migration.LegacyImportSession
import com.leoho.buyledger.shared.migration.MigrationLedger
import kotlin.time.Clock
import org.koin.core.Koin

/** 一組共用物件；App 使用 `appSharedEnvironment` 的那一組，測試以 `makeSharedEnvironment` 各自建立 */
public class SharedEnvironment internal constructor(private val koin: Koin) {

    /** 這個環境的時鐘 */
    public fun clock(): Clock = koin.get()

    /** 共用資料庫的開啟與遷移狀態 */
    public fun migrationLedger(): MigrationLedger = koin.get()

    /** 移開共用資料庫的入口 */
    public fun ledgerReset(): LedgerReset = koin.get()

    /** 開始一次匯入；每次呼叫都是新的實例 */
    public fun makeLegacyImportSession(): LegacyImportSession = koin.get()

    /** 關閉資料庫連線，之後的讀寫都失敗；測試刪除暫存目錄之前呼叫 */
    public suspend fun close() {
        koin.get<DatabaseHandle>().close()
    }
}
