package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.PhotoNormalizationSpec
import com.leoho.buyledger.shared.data.CampaignLedger
import com.leoho.buyledger.shared.data.CurrencyCache
import com.leoho.buyledger.shared.data.LaunchLedger
import com.leoho.buyledger.shared.data.LedgerInspector
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LookupLedger
import com.leoho.buyledger.shared.data.OrderLedger
import com.leoho.buyledger.shared.migration.LedgerReset
import com.leoho.buyledger.shared.migration.LegacyImportSession
import com.leoho.buyledger.shared.migration.MigrationLedger
import com.leoho.buyledger.shared.migration.PrimarySwitchJournal
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryStore
import com.leoho.buyledger.shared.presentation.aisummary.wrapAISummaryStore
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailStore
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormStore
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListStore
import com.leoho.buyledger.shared.presentation.campaigns.wrapCampaignDetailStore
import com.leoho.buyledger.shared.presentation.campaigns.wrapCampaignEditFormStore
import com.leoho.buyledger.shared.presentation.campaigns.wrapCampaignListStore
import com.leoho.buyledger.shared.presentation.customers.CustomersStore
import com.leoho.buyledger.shared.presentation.customers.wrapCustomersStore
import com.leoho.buyledger.shared.presentation.dashboard.DashboardStore
import com.leoho.buyledger.shared.presentation.dashboard.wrapDashboardStore
import com.leoho.buyledger.shared.presentation.fx.FXStore
import com.leoho.buyledger.shared.presentation.fx.wrapFXStore
import com.leoho.buyledger.shared.presentation.insights.InsightsStore
import com.leoho.buyledger.shared.presentation.insights.wrapInsightsStore
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementStore
import com.leoho.buyledger.shared.presentation.lookups.feeitems.wrapFeeItemManagementStore
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementStore
import com.leoho.buyledger.shared.presentation.lookups.management.wrapLookupManagementStore
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementStore
import com.leoho.buyledger.shared.presentation.lookups.ordersources.wrapOrderSourceManagementStore
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementStore
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.wrapPaymentMethodManagementStore
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailStore
import com.leoho.buyledger.shared.presentation.orderdetail.wrapOrderDetailStore
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditStore
import com.leoho.buyledger.shared.presentation.orderedit.wrapOrderEditStore
import com.leoho.buyledger.shared.presentation.orderlist.OrderListStore
import com.leoho.buyledger.shared.presentation.orderlist.wrapOrderListStore
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeStore
import com.leoho.buyledger.shared.presentation.ordermerge.wrapOrderMergeStore
import com.leoho.buyledger.shared.presentation.quote.QuoteStore
import com.leoho.buyledger.shared.presentation.quote.wrapQuoteStore
import com.leoho.buyledger.shared.presentation.session.AppSessionStore
import com.leoho.buyledger.shared.presentation.session.wrapAppSessionStore
import com.leoho.buyledger.shared.presentation.settings.SettingsStore
import com.leoho.buyledger.shared.presentation.settings.wrapSettingsStore
import org.koin.core.Koin
import kotlin.time.Clock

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
     * 啟動準備開啟、建立與移開帳本的入口；只有啟動準備可以使用
     *
     * @return 這個環境唯一的 [LaunchLedger]；剛建立環境時帳本還沒有開啟
     */
    public fun launchLedger(): LaunchLedger = koin.get()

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
     * @return 每次呼叫都是新的 [CustomersStore]，用完要呼叫它的 `close()`
     */
    public fun makeCustomersStore(): CustomersStore = wrapCustomersStore(koin.buildCustomersStore())

    /**
     * 建立 AI 摘要的 Store 並立刻開始產生摘要；在主執行緒呼叫
     *
     * @param prompt 已組好的摘要指令
     * @param providerId 供應商代碼
     * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
     * @return 每次呼叫都是新的 [AISummaryStore]，用完要呼叫它的 `close()`
     */
    public fun makeAISummaryStore(
        prompt: String,
        providerId: String,
        chosenModel: String?,
    ): AISummaryStore = wrapAISummaryStore(koin.buildAISummaryStore(prompt, providerId, chosenModel))

    /**
     * 以保存的設定建立設定頁的 Store；在主執行緒呼叫
     *
     * @param appVersion App 的版本與建置號
     * @param legacyData 舊版資料的狀態，沒有舊版資料時不顯示資料遷移狀態頁的入口
     * @return 每次呼叫都是新的 [SettingsStore]，用完要呼叫它的 `close()`
     */
    public fun makeSettingsStore(appVersion: String, legacyData: LegacyDataState): SettingsStore =
        wrapSettingsStore(koin.buildSettingsStore(appVersion, legacyData))

    /**
     * 建立總覽的 Store 並立刻開始讀取訂單與開團；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [DashboardStore]，用完要呼叫它的 `close()`
     */
    public fun makeDashboardStore(): DashboardStore = wrapDashboardStore(koin.buildDashboardStore())

    /**
     * 建立分析的 Store 並立刻開始讀取訂單與開團；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [InsightsStore]，用完要呼叫它的 `close()`
     */
    public fun makeInsightsStore(): InsightsStore = wrapInsightsStore(koin.buildInsightsStore())

    /**
     * 建立匯率頁的 Store 並立刻開始讀取匯率與幣別清單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [FXStore]，用完要呼叫它的 `close()`
     */
    public fun makeFXStore(): FXStore = wrapFXStore(koin.buildFXStore())

    /**
     * 建立報價的 Store 並立刻開始讀取主檔、匯率與幣別清單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [QuoteStore]，用完要呼叫它的 `close()`
     */
    public fun makeQuoteStore(): QuoteStore = wrapQuoteStore(koin.buildQuoteStore())

    /**
     * 建立商品類別或對帳狀態管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @param kind 要管理的主檔種類
     * @return 每次呼叫都是新的 [LookupManagementStore]，用完要呼叫它的 `close()`
     */
    public fun makeLookupManagementStore(kind: LookupManagementKind): LookupManagementStore =
        wrapLookupManagementStore(koin.buildLookupManagementStore(kind))

    /**
     * 建立付款方式管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [PaymentMethodManagementStore]，用完要呼叫它的 `close()`
     */
    public fun makePaymentMethodManagementStore(): PaymentMethodManagementStore =
        wrapPaymentMethodManagementStore(koin.buildPaymentMethodManagementStore())

    /**
     * 建立費用項目管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [FeeItemManagementStore]，用完要呼叫它的 `close()`
     */
    public fun makeFeeItemManagementStore(): FeeItemManagementStore =
        wrapFeeItemManagementStore(koin.buildFeeItemManagementStore())

    /**
     * 建立訂單來源管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [OrderSourceManagementStore]，用完要呼叫它的 `close()`
     */
    public fun makeOrderSourceManagementStore(): OrderSourceManagementStore =
        wrapOrderSourceManagementStore(koin.buildOrderSourceManagementStore())

    /**
     * 建立開團清單的 Store 並立刻開始讀取開團與訂單；在主執行緒呼叫
     *
     * @param windowId 清單所屬的視窗，同一個視窗的詳情與表單要傳入相同的值，行事曆提醒的結果才會由這個清單告知
     * @return 每次呼叫都是新的 [CampaignListStore]，用完要呼叫它的 `close()`
     */
    public fun makeCampaignListStore(windowId: String): CampaignListStore =
        wrapCampaignListStore(koin.buildCampaignListStore(windowId))

    /**
     * 建立開團詳情的 Store 並立刻開始讀取開團與訂單；在主執行緒呼叫
     *
     * @param windowId 詳情所屬的視窗，和同一個視窗的清單相同
     * @param campaignId 開團的識別碼
     * @param isShowingUnpaidOnly 分貨清單一開始是否只顯示還沒全部收款的客戶
     * @return 每次呼叫都是新的 [CampaignDetailStore]，用完要呼叫它的 `close()`
     */
    public fun makeCampaignDetailStore(
        windowId: String,
        campaignId: String,
        isShowingUnpaidOnly: Boolean,
    ): CampaignDetailStore =
        wrapCampaignDetailStore(koin.buildCampaignDetailStore(windowId, campaignId, isShowingUnpaidOnly))

    /**
     * 建立開團表單的 Store；編輯時立刻開始讀取開團；在主執行緒呼叫
     *
     * @param windowId 表單所屬的視窗，和同一個視窗的清單相同
     * @param campaignId 要編輯的開團識別碼；新增時為 `null`
     * @return 每次呼叫都是新的 [CampaignEditFormStore]，用完要呼叫它的 `close()`
     */
    public fun makeCampaignEditFormStore(windowId: String, campaignId: String?): CampaignEditFormStore =
        wrapCampaignEditFormStore(koin.buildCampaignEditFormStore(windowId, campaignId))

    /**
     * 建立 App 層級的 Store 並立刻開始啟動準備；在主執行緒呼叫
     *
     * 一個行程只建立一次，所有視窗共用。建立後要送一次目前的場景階段
     *
     * @param preparer 平台的啟動準備
     * @return 每次呼叫都是新的 [AppSessionStore]
     */
    public fun makeAppSessionStore(preparer: AppLaunchPreparer): AppSessionStore =
        wrapAppSessionStore(koin.buildAppSessionStore(preparer))

    /**
     * 建立訂單清單的 Store 並立刻開始讀取帳本；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [OrderListStore]，用完要呼叫它的 `close()`
     */
    public fun makeOrderListStore(): OrderListStore = wrapOrderListStore(koin.buildOrderListStore())

    /**
     * 建立訂單詳情的 Store 並立刻開始讀取訂單；在主執行緒呼叫
     *
     * @param orderId 要顯示的訂單編號
     * @return 每次呼叫都是新的 [OrderDetailStore]，用完要呼叫它的 `close()`
     */
    public fun makeOrderDetailStore(orderId: String): OrderDetailStore =
        wrapOrderDetailStore(koin.buildOrderDetailStore(orderId))

    /**
     * 建立合併訂單畫面的 Store 並立刻開始讀取訂單；在主執行緒呼叫
     *
     * @param primaryId 主訂單編號
     * @return 每次呼叫都是新的 [OrderMergeStore]，用完要呼叫它的 `close()`
     */
    public fun makeOrderMergeStore(primaryId: String): OrderMergeStore =
        wrapOrderMergeStore(koin.buildOrderMergeStore(primaryId))

    /**
     * 建立訂單表單的 Store 並立刻開始讀取帳本；在主執行緒呼叫
     *
     * @param seed 開啟表單的方式
     * @return 每次呼叫都是新的 [OrderEditStore]，用完要呼叫它的 `close()`
     */
    public fun makeOrderEditStore(seed: OrderEditSeed): OrderEditStore =
        wrapOrderEditStore(koin.buildOrderEditStore(seed))

    /**
     * 照片存進帳本之前的正規化規格
     *
     * @return 兩個平台共用的數值
     */
    public fun photoNormalizationSpec(): PhotoNormalizationSpec = PhotoNormalizationSpec

    /**
     * 照片存進帳本之前放置暫存檔的目錄，交給 Store 與匯入的路徑都要在這裡
     *
     * @return 目錄的路徑；目錄不一定已經建立
     */
    public fun photoStagingDirectory(): String = koin.get<LedgerStorageLocation>().photoStagingDirectory

    /**
     * 讀取訂單
     *
     * @return 這個環境唯一的 [OrderLedger]
     */
    public fun orderLedger(): OrderLedger = koin.get()

    /**
     * 讀取開團與行事曆提醒的對應
     *
     * @return 這個環境唯一的 [CampaignLedger]
     */
    public fun campaignLedger(): CampaignLedger = koin.get()

    /**
     * 讀取主檔
     *
     * @return 這個環境唯一的 [LookupLedger]
     */
    public fun lookupLedger(): LookupLedger = koin.get()

    /**
     * 讀寫幣別清單的快取
     *
     * @return 這個環境唯一的 [CurrencyCache]
     */
    public fun currencyCache(): CurrencyCache = koin.get()

    /**
     * 取得整份帳本的內容與校驗
     *
     * @return 這個環境唯一的 [LedgerInspector]
     */
    public fun ledgerInspector(): LedgerInspector = koin.get()

    /**
     * 改變主要來源的紀錄
     *
     * @return 這個環境唯一的 [PrimarySwitchJournal]
     */
    public fun primarySwitchJournal(): PrimarySwitchJournal = koin.get()

    /**
     * 等到畫面的 Store 啟動的寫入全部結束；App 進入背景時呼叫
     *
     * @throws CancellationException 呼叫端被取消時；寫入照常進行
     */
    public suspend fun waitForCommits() {
        storeRuntime().waitForCommits()
    }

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
        koin.closeSharedObjects()
    }
}
