package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import com.leoho.buyledger.ui.overlay.PresentationTracker
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

/**
 * App 的導覽：目前的分頁、每個分頁的返回堆疊、四個根畫面的 Store，以及離開的畫面寫入失敗時的通知
 *
 * 函式都在主執行緒呼叫
 *
 * @property sessionState 整個行程共用的啟動與鎖定狀態
 * @property sendToSession 送出意圖給 App 層級的 Store
 * @property rootStoreFactories 建立四個根畫面的 Store
 * @param restored 之前保存的分頁與返回堆疊；沒有時從第一個畫面開始
 * @param scope 追蹤狀態的工作，壽命和這個物件相同
 * @property presentations 不在返回堆疊上的對話框與 sheet
 */
class AppCoordinator(
    val sessionState: StateFlow<AppSessionState>,
    private val sendToSession: (AppSessionIntent) -> Unit,
    private val rootStoreFactories: RootStoreFactories,
    restored: TabNavigationSnapshot<AppScreenKey>?,
    scope: CoroutineScope,
    val presentations: PresentationTracker,
) {

    /** 目前的分頁與每個分頁的返回堆疊 */
    val navigation: TabNavigation<AppScreenKey> =
        TabNavigation(roots = AppTab.entries.associate { it.name to it.root }, restored = restored)

    /** 四個根畫面的 Store；資料還不能使用時為 `null` */
    var rootStores: RootStores? by mutableStateOf(null)
        private set

    /** 正在顯示的寫入失敗通知包含的失敗總數；沒有顯示時為 `null` */
    var shownLateFailureCount: Long? by mutableStateOf(null)
        private set

    /** 總覽分頁 */
    val dashboard = DashboardCoordinator(navigate = ::navigate)

    /** 訂單分頁 */
    val orders = OrdersCoordinator(
        backStack = backStack(AppTab.ORDERS),
        list = { rootStores?.orderList },
        isTabSelected = { selectedTab == AppTab.ORDERS },
        navigate = ::navigate,
    )

    /** 開團分頁 */
    val campaigns = CampaignsCoordinator(
        backStack = backStack(AppTab.CAMPAIGNS),
        list = { rootStores?.campaignList },
        navigate = ::navigate,
    )

    /** 分析分頁 */
    val insights = InsightsCoordinator(navigate = ::navigate)

    /** 更多分頁 */
    val more = MoreCoordinator(backStack = backStack(AppTab.MORE), navigate = ::navigate)

    /** 目前的分頁 */
    val selectedTab: AppTab
        get() = AppTab.valueOf(navigation.selectedTabId)

    init {
        scope.launch { followDataAvailability() }
        scope.launch { presentLateFailures() }
    }

    /**
     * 切換分頁；每個分頁的返回堆疊都不變，選擇目前的分頁時不做事
     *
     * 離開的分頁停止計算之後，進入的分頁才以最新的內容計算
     *
     * @param tab 要顯示的分頁
     */
    fun select(tab: AppTab) {
        val previousTab = selectedTab
        if (tab == previousTab) return
        rootStores?.changeVisibility(previousTab, isVisible = false)
        navigation.selectTab(tab.name)
        rootStores?.changeVisibility(tab, isVisible = true)
    }

    /**
     * 送出使用者在啟動或鎖定畫面的操作
     *
     * @param intent App 層級的意圖
     */
    fun send(intent: AppSessionIntent) {
        sendToSession(intent)
    }

    /**
     * 開啟共用的 Store 要求的目的地；資料還不能使用時不做事
     *
     * @param destination 目的地
     */
    fun navigate(destination: Destination) {
        if (sessionState.value.phase != LaunchPhase.DataAvailable) return
        when (destination) {
            is Destination.OrdersOfCustomer ->
                showOrders(OrderListIntent.CustomerOrdersRequested(destination.customerName))

            is Destination.OrdersOfCategory ->
                showOrders(OrderListIntent.CategoryOrdersRequested(destination.categoryName))

            Destination.AllOrders -> select(AppTab.ORDERS)

            is Destination.OrderDetail -> {
                select(AppTab.ORDERS)
                orders.openDetail(destination.orderId)
            }

            is Destination.OrderForm -> {
                val opening = destination.seed.toOpening() ?: return
                select(AppTab.ORDERS)
                orders.present(AppScreenKey.OrderForm(opening))
            }

            is Destination.OrderMerge -> {
                select(AppTab.ORDERS)
                orders.present(AppScreenKey.OrderMerge(destination.primaryId))
            }

            Destination.AllCampaigns -> select(AppTab.CAMPAIGNS)

            is Destination.CampaignDetail -> {
                select(AppTab.CAMPAIGNS)
                campaigns.showDetail(destination.campaignId)
            }

            is Destination.CampaignForm -> {
                select(AppTab.CAMPAIGNS)
                campaigns.showForm(destination.campaignId)
            }

            Destination.Settings -> {
                select(AppTab.MORE)
                more.showSettings()
            }

            // Android 沒有舊版資料要搬移，設定頁不顯示這個入口
            Destination.MigrationStatus -> Unit
        }
    }

    /** 使用者看過寫入失敗的通知；顯示期間又發生的失敗會再告知一次 */
    fun dismissLateFailureNotice() {
        val shownCount = shownLateFailureCount ?: return
        shownLateFailureCount = null
        sendToSession(AppSessionIntent.LateFailureNoticeDismissed(shownCount))
    }

    /** 關閉四個根畫面的 Store，並處理還沒取走的輸出；在其他畫面的 Store 都關閉之後呼叫 */
    fun close() {
        val closing = rootStores ?: return
        rootStores = null
        closing.close()
    }

    /**
     * 取得一個分頁的返回堆疊
     *
     * @param tab 分頁
     * @return 這個分頁的返回堆疊
     */
    private fun backStack(tab: AppTab): TabBackStack<AppScreenKey> = navigation.backStacks.getValue(tab.name)

    /**
     * 切換到訂單分頁，只列出符合條件的訂單
     *
     * @param intent 指定客戶或類別的意圖
     */
    private fun showOrders(intent: OrderListIntent) {
        select(AppTab.ORDERS)
        orders.showOrders(intent)
    }

    /** 資料可以使用時建立根畫面的 Store，不能再使用時關閉；直到取消才返回 */
    private suspend fun followDataAvailability() {
        sessionState
            .map { it.phase == LaunchPhase.DataAvailable }
            .distinctUntilChanged()
            .collectLatest { isAvailable ->
                if (isAvailable) {
                    openRootStores().orderList.state.collect { orders.listStateChanged() }
                } else {
                    leaveContent()
                }
            }
    }

    /**
     * 建立四個根畫面的 Store，已經建立時沿用；新的 Store 以為自己在畫面上，所以告知其他分頁的 Store 它們不在
     *
     * @return 目前使用的 Store
     */
    private fun openRootStores(): RootStores = rootStores ?: RootStores(
        dashboard = StoreHandle(rootStoreFactories.dashboard(), dashboard::handle),
        orderList = StoreHandle(rootStoreFactories.orderList(), orders::handleList),
        campaignList = StoreHandle(rootStoreFactories.campaignList(), campaigns::handleList),
        insights = StoreHandle(rootStoreFactories.insights(), insights::handle),
    ).also { opened ->
        rootStores = opened
        AppTab.entries.filter { it != selectedTab }.forEach { opened.changeVisibility(it, isVisible = false) }
    }

    /**
     * 資料不能再使用：每個分頁回到第一個畫面，再關閉根畫面的 Store；還沒建立過時保留還原的返回堆疊
     *
     * Android 目前不會在建立之後走到這裡：帳本可以使用之後，`AndroidLaunchPreparer` 不再送出其他結果
     *
     * 移除的各層要等重組與離開的動畫結束才關閉，比根畫面的 Store 晚。它們最後的輸出仍由各分頁的 Coordinator 處理，
     * 但可能在 `reset` 之後才改到 Coordinator 的狀態，例如訂單詳情自行關閉的原因，資料恢復後就會顯示舊的說明；
     * 之後會走到時，要先改成等各層都關閉，再清除這些狀態並關閉根畫面的 Store
     */
    private fun leaveContent() {
        if (rootStores == null) return
        orders.reset()
        campaigns.reset()
        more.reset()
        close()
    }

    /**
     * 有還沒告知的失敗，而且沒有開著表單、sheet 或對話框時顯示通知；直到取消才返回
     *
     * 顯示之前稍等一下，讓離開的畫面播完動畫，接連發生的失敗也合併成一則
     */
    private suspend fun presentLateFailures() {
        val isBlocked = snapshotFlow {
            navigation.backStacks.values.any { it.isPresentingItem } || presentations.isPresenting ||
                shownLateFailureCount != null
        }
        combine(sessionState.map { it.showsLateFailureNotice }, isBlocked) { isNeeded, blocked ->
            when {
                !isNeeded -> NoticeStep.HIDE
                blocked -> NoticeStep.KEEP
                else -> NoticeStep.SHOW
            }
        }.distinctUntilChanged().collectLatest { step ->
            when (step) {
                NoticeStep.HIDE -> shownLateFailureCount = null

                NoticeStep.KEEP -> Unit

                NoticeStep.SHOW -> {
                    delay(NOTICE_DELAY)
                    shownLateFailureCount = sessionState.value.lateFailureCount
                }
            }
        }
    }

    /** 寫入失敗通知的下一步 */
    private enum class NoticeStep {

        /** 沒有要告知的失敗，或現在看不到主內容 */
        HIDE,

        /** 已經在顯示，或要等表單、sheet 與對話框關閉 */
        KEEP,

        /** 可以顯示 */
        SHOW,
    }

    /** 通知的時間 */
    private companion object {

        /** 可以顯示之後等待的時間，和 iOS 相同 */
        val NOTICE_DELAY: Duration = 1.seconds
    }
}
