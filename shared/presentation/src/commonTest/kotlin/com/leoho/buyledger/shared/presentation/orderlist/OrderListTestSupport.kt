package com.leoho.buyledger.shared.presentation.orderlist

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.MockLedgerQuerySource
import com.leoho.buyledger.shared.presentation.settings.MockPreferenceStorage
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.ControlledEnvironmentEvents
import com.leoho.buyledger.shared.presentation.statistics.makeLedgerOrder
import com.leoho.buyledger.shared.presentation.statistics.taipeiCalendar
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlinx.coroutines.CoroutineScope
import kotlin.time.Instant

/** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
internal val listCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

/** 測試的現在時間，台北時間 2026-05-12 (週二) 中午 */
internal val listNow: Instant = taipeiTime("2026-05-12T12:00:00")

/**
 * 測試用的訂單
 *
 * @param id 訂單編號
 * @param date 訂單日期，預設是現在時間的當天上午
 * @param customerName 客戶名稱
 * @param initials 客戶姓名縮寫
 * @param status 訂單狀態
 * @param categories 商品類別名稱
 * @param campaignNames 所屬的開團名稱
 * @param paymentMethod 付款方式名稱
 * @param orderSource 訂單來源名稱
 * @param items 商品明細
 * @param currency 幣別
 * @param notes 備註
 * @return 向客戶收取 100 的 [LedgerOrder]
 */
internal fun makeListOrder(
    id: String,
    date: Instant = taipeiTime("2026-05-12T10:00:00"),
    customerName: String = "Amy",
    initials: String = "A",
    status: OrderStatus = OrderStatus.CONFIRMED,
    categories: List<String> = emptyList(),
    campaignNames: List<String> = emptyList(),
    paymentMethod: String = "",
    orderSource: String = "",
    items: List<LedgerOrderItem> = emptyList(),
    currency: CurrencyCode = CurrencyCode.TWD,
    notes: String = "",
): LedgerOrder = makeLedgerOrder(
    id = id,
    chargedAmount = "100",
    date = date,
    status = status,
    categories = categories,
    campaignNames = campaignNames,
).copy(
    customer = LedgerCustomer(name = customerName, initials = initials, tier = CustomerTier.REGULAR),
    paymentMethod = paymentMethod,
    orderSource = orderSource,
    items = items,
    currency = currency,
    notes = notes,
)

/**
 * 測試用的商品
 *
 * @param name 商品名稱
 * @param quantity 數量
 * @param unitPrice 單價
 * @return 編號由名稱組成的商品
 */
internal fun makeListItem(
    name: String,
    quantity: Int = 1,
    unitPrice: String = "10",
): LedgerOrderItem =
    LedgerOrderItem(id = "item-$name", name = name, quantity = quantity, unitPrice = BigDecimal.parseString(unitPrice))

/**
 * 一次讀到的時間與曆法
 *
 * @param now 現在時間
 * @param settings 曆法設定
 * @return 依設定建立日曆的 [OrderListMoment]
 */
internal fun makeListMoment(
    now: Instant = listNow,
    settings: LedgerCalendarSettings = taipeiCalendar,
): OrderListMoment = OrderListMoment(
    now = now,
    calendarSettings = settings,
    calendar = requireNotNull(LedgerCalendar.from(settings.timeZoneId, settings.firstWeekday)),
)

/**
 * 不經 Store，直接整理出已經讀到內容的狀態
 *
 * @param orders 全部訂單，依帳本的順序
 * @param campaigns 全部開團
 * @param catalog 類別與付款方式主檔
 * @param moment 時間與曆法
 * @return 沒有任何篩選的清單狀態
 */
internal fun loadedListState(
    orders: List<LedgerOrder>,
    campaigns: List<Campaign> = emptyList(),
    catalog: OrderListCatalog = OrderListCatalog(),
    moment: OrderListMoment = makeListMoment(),
): OrderListState {
    val data = makeOrderListData(orders, campaigns, catalog, moment, previous = null, listCollator)
    return OrderListState(inputs = OrderListInputs(catalog = catalog, moment = moment))
        .receivingData(data)
        .state
}

/**
 * 目前列出的訂單編號
 *
 * @return 依清單順序的編號
 */
internal fun OrderListState.listedIds(): List<String> = rows.map { it.id }

/**
 * 有進行中與已結束開團的類別範例
 *
 * 進行中是 3C、美妝與零食；保健、食品、書籍與精品不屬於進行中的開團
 *
 * @return 訂單、開團與主檔的類別
 */
internal fun makeCategoryExample(): Triple<List<LedgerOrder>, List<Campaign>, List<String>> {
    fun campaign(
        name: String,
        closeDate: String,
        status: CampaignStatus,
    ) = Campaign(
        id = "$name-id",
        name = name,
        openDate = taipeiTime("2026-04-01T00:00:00"),
        closeDate = taipeiTime(closeDate),
        status = status,
        settledDate = null,
        notes = "",
    )
    val campaigns = listOf(
        campaign("春季團", "2026-05-20T00:00:00", CampaignStatus.ONGOING),
        campaign("冬季團", "2026-01-31T00:00:00", CampaignStatus.CLOSED),
        campaign("舊團", "2026-04-15T00:00:00", CampaignStatus.ONGOING),
    )
    val orders = listOf(
        makeListOrder("O1", categories = listOf("美妝"), campaignNames = listOf("春季團")),
        makeListOrder("O2", categories = listOf("3C", "零食"), campaignNames = listOf("冬季團", "春季團")),
        makeListOrder("O3", categories = listOf("精品"), campaignNames = listOf("冬季團")),
        makeListOrder("O4", categories = listOf("食品"), campaignNames = listOf("舊團")),
        makeListOrder("O5", categories = listOf("書籍")),
        makeListOrder("O6", categories = listOf("精品"), campaignNames = listOf("已刪除團")),
    )
    return Triple(orders, campaigns, listOf("3C", "保健", "美妝", "食品", "書籍", "零食", "精品"))
}

/**
 * 直接呼叫 reducer 用的受測物件，查詢與寫入都是替身
 *
 * @param scope 偏好與環境事件使用的範圍
 * @return 訂單清單的 reducer
 */
internal fun makeListReducer(scope: CoroutineScope): OrderListReducer = OrderListReducer(
    orders = MockLedgerQuerySource(),
    campaigns = MockLedgerQuerySource(),
    lookups = MockLedgerQuerySource(),
    edits = MockOrderListEdits(),
    preferences = PreferencesRepository(MockPreferenceStorage(), scope),
    environmentEvents = AppEnvironmentEventBus(ControlledEnvironmentEvents(), scope),
    clock = AdjustableClock(listNow),
    calendarSource = AdjustableCalendarSource(),
    nameCollator = listCollator,
)

/**
 * 依序處理多個意圖後的結果
 *
 * @property state 最後的狀態
 * @property effects 全部要啟動的副作用
 * @property outputs 全部送出的輸出
 */
internal class ListReduction(
    val state: OrderListState,
    val effects: List<Effect<OrderListIntent>>,
    val outputs: List<OrderListOutput>,
)

/**
 * 依序處理意圖
 *
 * @param state 開始的狀態
 * @param intents 要處理的意圖
 * @return 最後的狀態與累積的副作用、輸出
 */
internal fun OrderListReducer.reduceAll(state: OrderListState, vararg intents: OrderListIntent): ListReduction {
    var current = state
    val effects = mutableListOf<Effect<OrderListIntent>>()
    val outputs = mutableListOf<OrderListOutput>()
    for (intent in intents) {
        val next = reduce(current, intent)
        current = next.state
        effects.addAll(next.effects)
        outputs.addAll(next.outputs)
    }
    return ListReduction(current, effects, outputs)
}

/**
 * 副作用的鍵
 *
 * @return 依啟動順序排列的鍵；取消的副作用也算
 */
internal fun ListReduction.effectKeys(): List<EffectKey> = effects.map {
    when (it) {
        is Effect.Run -> it.key
        is Effect.Commit -> it.key
        is Effect.Cancel -> it.key
    }
}
