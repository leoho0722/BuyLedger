package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LaunchLedger
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryOutput
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.customers.CustomersIntent
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import com.leoho.buyledger.shared.presentation.customers.CustomersState
import com.leoho.buyledger.shared.presentation.dashboard.DashboardIntent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardOutput
import com.leoho.buyledger.shared.presentation.dashboard.DashboardState
import com.leoho.buyledger.shared.presentation.fx.FXIntent
import com.leoho.buyledger.shared.presentation.fx.FXOutput
import com.leoho.buyledger.shared.presentation.fx.FXState
import com.leoho.buyledger.shared.presentation.insights.InsightsIntent
import com.leoho.buyledger.shared.presentation.insights.InsightsOutput
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementState
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementState
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementState
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementState
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailIntent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailOutput
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailState
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeIntent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeOutput
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeState
import com.leoho.buyledger.shared.presentation.quote.QuoteIntent
import com.leoho.buyledger.shared.presentation.quote.QuoteOutput
import com.leoho.buyledger.shared.presentation.quote.QuoteState
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionOutput
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import org.koin.core.Koin

/**
 * 一組共用物件；App 使用 [appSharedEnvironment] 的那一組，測試以 [makeSharedEnvironment] 各自建立
 *
 * @property koin 提供這組物件的容器
 */
public class AndroidSharedEnvironment internal constructor(internal val koin: Koin) {

    /**
     * 共用資料庫的連線，只給測試寫入與檢查內容
     *
     * @return 這個環境唯一的 [DatabaseHandle]；剛建立環境時還沒有開啟
     */
    @SharedTestingApi
    public fun databaseHandle(): DatabaseHandle = koin.get()

    /**
     * 啟動準備開啟、建立與移開帳本的入口；只有啟動準備可以使用
     *
     * @return 這個環境唯一的 [LaunchLedger]；剛建立環境時帳本還沒有開啟
     */
    public fun launchLedger(): LaunchLedger = koin.get()

    /**
     * 建立 App 層級的 Store 並立刻開始啟動準備；在主執行緒呼叫
     *
     * 一個行程只建立一次，所有畫面共用。建立後要送一次目前的場景階段
     *
     * @param preparer 平台的啟動準備
     * @return 每次呼叫都是新的 [Store]
     */
    public fun makeAppSessionStore(
        preparer: AppLaunchPreparer,
    ): Store<AppSessionState, AppSessionIntent, AppSessionOutput> = koin.buildAppSessionStore(preparer)

    /**
     * 建立總覽的 Store 並立刻開始讀取訂單與開團；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeDashboardStore(): Store<DashboardState, DashboardIntent, DashboardOutput> =
        koin.buildDashboardStore()

    /**
     * 建立訂單清單的 Store 並立刻開始讀取帳本；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeOrderListStore(): Store<OrderListState, OrderListIntent, OrderListOutput> =
        koin.buildOrderListStore()

    /**
     * 建立訂單詳情的 Store 並立刻開始讀取訂單；在主執行緒呼叫
     *
     * @param orderId 要顯示的訂單編號
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeOrderDetailStore(orderId: String): Store<OrderDetailState, OrderDetailIntent, OrderDetailOutput> =
        koin.buildOrderDetailStore(orderId)

    /**
     * 建立訂單表單的 Store 並立刻開始讀取帳本；在主執行緒呼叫
     *
     * @param seed 開啟表單的方式
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeOrderEditStore(seed: OrderEditSeed): Store<OrderEditState, OrderEditIntent, OrderEditOutput> =
        koin.buildOrderEditStore(seed)

    /**
     * 建立合併訂單畫面的 Store 並立刻開始讀取訂單；在主執行緒呼叫
     *
     * @param primaryId 主訂單編號
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeOrderMergeStore(primaryId: String): Store<OrderMergeState, OrderMergeIntent, OrderMergeOutput> =
        koin.buildOrderMergeStore(primaryId)

    /**
     * 建立開團清單的 Store 並立刻開始讀取開團與訂單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeCampaignListStore(): Store<CampaignListState, CampaignListIntent, CampaignListOutput> =
        koin.buildCampaignListStore(WINDOW_ID)

    /**
     * 建立開團詳情的 Store 並立刻開始讀取開團與訂單；在主執行緒呼叫
     *
     * @param campaignId 開團的識別碼
     * @param isShowingUnpaidOnly 分貨清單一開始是否只顯示還沒全部收款的客戶
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeCampaignDetailStore(
        campaignId: String,
        isShowingUnpaidOnly: Boolean,
    ): Store<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput> =
        koin.buildCampaignDetailStore(WINDOW_ID, campaignId, isShowingUnpaidOnly)

    /**
     * 建立開團表單的 Store；編輯時立刻開始讀取開團；在主執行緒呼叫
     *
     * @param campaignId 要編輯的開團識別碼；新增時為 `null`
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeCampaignEditFormStore(
        campaignId: String?,
    ): Store<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput> =
        koin.buildCampaignEditFormStore(WINDOW_ID, campaignId)

    /**
     * 建立客戶頁的 Store 並立刻開始讀取訂單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeCustomersStore(): Store<CustomersState, CustomersIntent, CustomersOutput> =
        koin.buildCustomersStore()

    /**
     * 建立分析的 Store 並立刻開始讀取訂單與開團；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeInsightsStore(): Store<InsightsState, InsightsIntent, InsightsOutput> = koin.buildInsightsStore()

    /**
     * 建立匯率頁的 Store 並立刻開始讀取匯率與幣別清單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeFXStore(): Store<FXState, FXIntent, FXOutput> = koin.buildFXStore()

    /**
     * 建立報價的 Store 並立刻開始讀取主檔、匯率與幣別清單；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeQuoteStore(): Store<QuoteState, QuoteIntent, QuoteOutput> = koin.buildQuoteStore()

    /**
     * 建立 AI 摘要的 Store 並立刻開始產生摘要；在主執行緒呼叫
     *
     * @param prompt 已組好的摘要指令
     * @param providerId 供應商代碼
     * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeAISummaryStore(
        prompt: String,
        providerId: String,
        chosenModel: String?,
    ): Store<AISummaryState, AISummaryIntent, AISummaryOutput> =
        koin.buildAISummaryStore(prompt, providerId, chosenModel)

    /**
     * 以保存的設定建立設定頁的 Store；在主執行緒呼叫
     *
     * Android 沒有舊版資料，畫面不會出現資料遷移的入口
     *
     * @param appVersion App 的版本與建置號
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeSettingsStore(appVersion: String): Store<SettingsState, SettingsIntent, SettingsOutput> =
        koin.buildSettingsStore(appVersion, LegacyDataState.ABSENT)

    /**
     * 建立商品類別或對帳狀態管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @param kind 要管理的主檔種類
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeLookupManagementStore(
        kind: LookupManagementKind,
    ): Store<LookupManagementState, LookupManagementIntent, LookupManagementOutput> =
        koin.buildLookupManagementStore(kind)

    /**
     * 建立付款方式管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makePaymentMethodManagementStore():
        Store<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput> =
        koin.buildPaymentMethodManagementStore()

    /**
     * 建立費用項目管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeFeeItemManagementStore():
        Store<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
        koin.buildFeeItemManagementStore()

    /**
     * 建立訂單來源管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
     *
     * @return 每次呼叫都是新的 [Store]，用完要呼叫 [Store.close]
     */
    public fun makeOrderSourceManagementStore():
        Store<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        koin.buildOrderSourceManagementStore()

    /**
     * 等到畫面的 Store 啟動的寫入全部結束
     *
     * @throws kotlinx.coroutines.CancellationException 呼叫端被取消時；寫入照常進行
     */
    public suspend fun waitForCommits() {
        koin.get<StoreRuntime>().waitForCommits()
    }

    /**
     * 等畫面的 Store 啟動的寫入結束、停止背景工作，再關閉資料庫連線，之後的讀寫都失敗
     *
     * 測試刪除暫存目錄之前呼叫；呼叫端被取消時也會做完才返回
     */
    public suspend fun close() {
        koin.closeSharedObjects()
    }
}

/** Android 只有一個視窗，開團的清單、詳情與表單都屬於它，行事曆提醒的結果一律由這個清單告知 */
private const val WINDOW_ID = "main"
