package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CampaignLedger
import com.leoho.buyledger.shared.data.CurrencyLedger
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerChangeFeed
import com.leoho.buyledger.shared.data.LedgerInspector
import com.leoho.buyledger.shared.data.LedgerManagedLookupKind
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
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryStoreFacade
import com.leoho.buyledger.shared.presentation.aisummary.makeAiSummaryStoreFacade
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailStoreFacade
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormStoreFacade
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListStoreFacade
import com.leoho.buyledger.shared.presentation.campaigns.makeCampaignDetailStoreFacade
import com.leoho.buyledger.shared.presentation.campaigns.makeCampaignEditFormStoreFacade
import com.leoho.buyledger.shared.presentation.campaigns.makeCampaignListStoreFacade
import com.leoho.buyledger.shared.presentation.customers.CustomersStoreFacade
import com.leoho.buyledger.shared.presentation.customers.makeCustomersStoreFacade
import com.leoho.buyledger.shared.presentation.dashboard.DashboardStoreFacade
import com.leoho.buyledger.shared.presentation.dashboard.makeDashboardStoreFacade
import com.leoho.buyledger.shared.presentation.fx.FxStoreFacade
import com.leoho.buyledger.shared.presentation.fx.makeFxStoreFacade
import com.leoho.buyledger.shared.presentation.insights.InsightsStoreFacade
import com.leoho.buyledger.shared.presentation.insights.makeInsightsStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.feeitems.makeFeeItemManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.management.makeLookupManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.ordersources.makeOrderSourceManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementStoreFacade
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.makePaymentMethodManagementStoreFacade
import com.leoho.buyledger.shared.presentation.quote.QuoteStoreFacade
import com.leoho.buyledger.shared.presentation.quote.makeQuoteStoreFacade
import com.leoho.buyledger.shared.presentation.settings.SettingsStoreFacade
import com.leoho.buyledger.shared.presentation.settings.makeSettingsStoreFacade
import kotlin.time.Clock
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.job
import kotlinx.coroutines.withContext
import org.koin.core.Koin

/**
 * 一組共用物件；App 使用 `appSharedEnvironment` 的那一組，測試以 `makeSharedEnvironment` 各自建立
 *
 * @property koin 提供這組物件的容器
 */
public class SharedEnvironment internal constructor(internal val koin: Koin) {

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
     * 建立客戶頁的 Store 並立刻開始讀取訂單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [CustomersStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeCustomersStore(): CustomersStoreFacade = makeCustomersStoreFacade(koin.buildCustomersStore())

    /**
     * 建立 AI 摘要的 Store 並立刻開始產生摘要；在主執行緒呼叫
     *
     * @param prompt 已組好的摘要指令
     * @param providerId 供應商代碼
     * @param model 供應商的模型名稱
     * @return 每次呼叫都是新的 [AiSummaryStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeAiSummaryStore(prompt: String, providerId: String, model: String): AiSummaryStoreFacade =
        makeAiSummaryStoreFacade(koin.buildAiSummaryStore(prompt, providerId, model))

    /**
     * 以保存的設定建立設定頁的 Store；在主執行緒呼叫
     *
     * @param authenticationReason 系統驗證對話框顯示的理由
     * @param appVersion App 的版本與建置號
     * @param showsMigrationStatusEntry 是否顯示資料遷移狀態頁的入口
     * @return 每次呼叫都是新的 [SettingsStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeSettingsStore(
        authenticationReason: String,
        appVersion: String,
        showsMigrationStatusEntry: Boolean,
    ): SettingsStoreFacade =
        makeSettingsStoreFacade(koin.buildSettingsStore(authenticationReason, appVersion, showsMigrationStatusEntry))

    /**
     * 建立總覽的 Store 並立刻開始讀取訂單與開團；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [DashboardStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeDashboardStore(): DashboardStoreFacade = makeDashboardStoreFacade(koin.buildDashboardStore())

    /**
     * 建立分析的 Store 並立刻開始讀取訂單與開團；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [InsightsStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeInsightsStore(): InsightsStoreFacade = makeInsightsStoreFacade(koin.buildInsightsStore())

    /**
     * 建立匯率頁的 Store 並立刻開始讀取匯率與幣別清單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [FxStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeFxStore(): FxStoreFacade = makeFxStoreFacade(koin.buildFxStore())

    /**
     * 建立報價的 Store 並立刻開始讀取主檔、匯率與幣別清單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [QuoteStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeQuoteStore(): QuoteStoreFacade = makeQuoteStoreFacade(koin.buildQuoteStore())

    /**
     * 建立商品類別或對帳狀態管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @param kind 要管理的主檔種類
     * @return 每次呼叫都是新的 [LookupManagementStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeLookupManagementStore(kind: LedgerManagedLookupKind): LookupManagementStoreFacade =
        makeLookupManagementStoreFacade(koin.buildLookupManagementStore(kind))

    /**
     * 建立付款方式管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [PaymentMethodManagementStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makePaymentMethodManagementStore(): PaymentMethodManagementStoreFacade =
        makePaymentMethodManagementStoreFacade(koin.buildPaymentMethodManagementStore())

    /**
     * 建立費用項目管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [FeeItemManagementStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeFeeItemManagementStore(): FeeItemManagementStoreFacade =
        makeFeeItemManagementStoreFacade(koin.buildFeeItemManagementStore())

    /**
     * 建立訂單來源管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [OrderSourceManagementStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeOrderSourceManagementStore(): OrderSourceManagementStoreFacade =
        makeOrderSourceManagementStoreFacade(koin.buildOrderSourceManagementStore())

    /**
     * 建立開團清單的 Store 並立刻開始讀取開團與訂單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [CampaignListStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeCampaignListStore(): CampaignListStoreFacade =
        makeCampaignListStoreFacade(koin.buildCampaignListStore())

    /**
     * 建立開團詳情的 Store 並立刻開始讀取開團與訂單；在主執行緒呼叫
     *
     * @param campaignId 開團的識別碼
     * @param isShowingUnpaidOnly 分貨清單一開始是否只顯示還沒全部收款的客戶
     * @return 每次呼叫都是新的 [CampaignDetailStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeCampaignDetailStore(campaignId: String, isShowingUnpaidOnly: Boolean): CampaignDetailStoreFacade =
        makeCampaignDetailStoreFacade(koin.buildCampaignDetailStore(campaignId, isShowingUnpaidOnly))

    /**
     * 建立開團表單的 Store；編輯時立刻開始讀取開團；在主執行緒呼叫
     *
     * @param campaignId 要編輯的開團識別碼；新增時為 `null`
     * @return 每次呼叫都是新的 [CampaignEditFormStoreFacade]，用完要呼叫它的 `close()`
     */
    public fun makeCampaignEditFormStore(campaignId: String?): CampaignEditFormStoreFacade =
        makeCampaignEditFormStoreFacade(koin.buildCampaignEditFormStore(campaignId))

    /**
     * 帳本寫入的唯一入口，用來接上寫回掛勾與執行排他的工作
     *
     * @return 這個環境唯一的 [LedgerWriter]
     */
    public fun ledgerWriter(): LedgerWriter = koin.get()

    /**
     * 帳本內容的變更通知
     *
     * @return 這個環境唯一的 [LedgerChangeFeed]
     */
    public fun ledgerChangeFeed(): LedgerChangeFeed = koin.get()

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

    /**
     * 等到畫面的 Store 啟動的寫入全部結束；App 進入背景時呼叫
     *
     * @throws CancellationException 呼叫端被取消時；寫入照常進行
     */
    public suspend fun waitForCommits() {
        storeRuntime().waitForCommits()
    }

    /**
     * 畫面關閉後才失敗、需要告知使用者的寫入總數
     *
     * @return 收集時先送出目前的次數，之後每次增加送出新值；來不及接收的中間值會略過
     */
    public fun lateFailureCount(): Flow<Long> = storeRuntime().lateFailureCount

    /**
     * 畫面的 Store 共用的執行環境
     *
     * @return 這個環境唯一的 [StoreRuntime]
     */
    internal fun storeRuntime(): StoreRuntime = koin.get()

    /**
     * 等畫面的 Store 啟動的寫入結束、停止帳本查詢的讀取與背景工作，再關閉資料庫連線，之後的讀寫都失敗
     *
     * 測試刪除暫存目錄之前呼叫；直接呼叫帳本寫入的測試要先等到結果
     */
    public suspend fun close() {
        // 呼叫端被取消時也要關閉連線，否則接著刪除的目錄還在使用
        withContext(NonCancellable) {
            waitForCommits()
            // 關閉連線會讓變更序號前進，查詢先停下來才不會再讀一次
            koin.get<CoroutineScope>(environmentScope).coroutineContext.job.cancelAndJoin()
            koin.get<DatabaseHandle>().close()
        }
    }
}
