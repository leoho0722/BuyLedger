package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CampaignLedger
import com.leoho.buyledger.shared.data.CurrencyLedger
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerInspector
import com.leoho.buyledger.shared.data.LedgerWriter
import com.leoho.buyledger.shared.data.LookupLedger
import com.leoho.buyledger.shared.data.OrderLedger
import com.leoho.buyledger.shared.migration.FormulaReconciliation
import com.leoho.buyledger.shared.migration.LandingJournal
import com.leoho.buyledger.shared.migration.LedgerReset
import com.leoho.buyledger.shared.migration.LegacyImportSession
import com.leoho.buyledger.shared.migration.MigrationLedger
import com.leoho.buyledger.shared.migration.ShadowJournal
import com.leoho.buyledger.shared.migration.SharedPrimaryJournal
import kotlin.time.Clock
import org.koin.core.Koin

/**
 * 一組共用物件；App 使用 `appSharedEnvironment` 的那一組，測試以 `makeSharedEnvironment` 各自建立
 *
 * @property koin 提供這組物件的容器
 */
public class SharedEnvironment internal constructor(private val koin: Koin) {

    /**
     * 這個環境的時鐘
     *
     * @return 設定有固定時間時永遠回報該時間的時鐘，否則是只到整毫秒的系統時鐘
     */
    public fun clock(): Clock = koin.get()

    /**
     * 共用資料庫的開啟與遷移狀態
     *
     * @return 這個環境唯一的 [MigrationLedger]
     */
    public fun migrationLedger(): MigrationLedger = koin.get()

    /**
     * 移開共用資料庫的入口
     *
     * @return 這個環境唯一的 [LedgerReset]
     */
    public fun ledgerReset(): LedgerReset = koin.get()

    /**
     * 建立一次匯入用的物件
     *
     * @return 每次呼叫都是新的 [LegacyImportSession]；一個實例只匯入一次
     */
    public fun makeLegacyImportSession(): LegacyImportSession = koin.get()

    /**
     * 帳本寫入的唯一入口，用來接上寫回掛勾與執行排他的工作
     *
     * @return 這個環境唯一的 [LedgerWriter]
     */
    public fun ledgerWriter(): LedgerWriter = koin.get()

    /**
     * 讀寫訂單
     *
     * @return 這個環境唯一的 [OrderLedger]
     */
    public fun orderLedger(): OrderLedger = koin.get()

    /**
     * 讀寫開團與行事曆提醒的對應
     *
     * @return 這個環境唯一的 [CampaignLedger]
     */
    public fun campaignLedger(): CampaignLedger = koin.get()

    /**
     * 讀寫主檔
     *
     * @return 這個環境唯一的 [LookupLedger]
     */
    public fun lookupLedger(): LookupLedger = koin.get()

    /**
     * 讀寫幣別清單的快取
     *
     * @return 這個環境唯一的 [CurrencyLedger]
     */
    public fun currencyLedger(): CurrencyLedger = koin.get()

    /**
     * 取得整份帳本的內容與校驗
     *
     * @return 這個環境唯一的 [LedgerInspector]
     */
    public fun ledgerInspector(): LedgerInspector = koin.get()

    /**
     * 影子期的紀錄
     *
     * @return 這個環境唯一的 [ShadowJournal]
     */
    public fun shadowJournal(): ShadowJournal = koin.get()

    /**
     * 把資料寫回平台資料庫的紀錄
     *
     * @return 這個環境唯一的 [LandingJournal]
     */
    public fun landingJournal(): LandingJournal = koin.get()

    /**
     * 以共用資料庫為主要來源之後的紀錄
     *
     * @return 這個環境唯一的 [SharedPrimaryJournal]
     */
    public fun sharedPrimaryJournal(): SharedPrimaryJournal = koin.get()

    /**
     * 以共用模組的公式計算平台交來的資料
     *
     * @return 這個環境唯一的 [FormulaReconciliation]
     */
    public fun formulaReconciliation(): FormulaReconciliation = koin.get()

    /** 關閉資料庫連線，之後的讀寫都失敗；測試刪除暫存目錄之前呼叫 */
    public suspend fun close() {
        koin.get<DatabaseHandle>().close()
    }
}
