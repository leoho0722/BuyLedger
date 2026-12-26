package com.leoho.buyledger.shared.presentation.statistics

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventEmitter
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvents
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import kotlin.time.Clock
import kotlin.time.Instant
import kotlinx.coroutines.channels.Channel

/** 台北時區的曆法設定，一週從週日開始 */
internal val taipeiCalendar = LedgerCalendarSettings(timeZoneId = "Asia/Taipei", firstWeekday = 1)

/**
 * 台北時間的某一刻
 *
 * @param localDateTime 不含時差的 ISO 8601 時間，例如 `2026-05-12T10:00:00`
 * @return 對應的時間
 */
internal fun taipeiTime(localDateTime: String): Instant = Instant.parse("$localDateTime+08:00")

/**
 * 由測試決定現在時間的時鐘
 *
 * @property instant 現在時間，測試可以改成之後的時間
 */
internal class AdjustableClock(var instant: Instant) : Clock {

    /**
     * 現在時間
     *
     * @return [instant]
     */
    override fun now(): Instant = instant
}

/**
 * 由測試決定設定的曆法來源
 *
 * @property settings 目前的設定，測試可以改成其他時區
 */
internal class AdjustableCalendarSource(var settings: LedgerCalendarSettings = taipeiCalendar) : LedgerCalendarSource {

    /** 不是 `null` 時，讀取設定丟出它 */
    var failure: Exception? = null

    /**
     * 目前的設定
     *
     * @return [settings]
     * @throws Exception [failure] 不是 `null` 時丟出它
     */
    override fun current(): LedgerCalendarSettings {
        failure?.let { throw it }
        return settings
    }
}

/** 由測試送出事件的環境事件平台 */
internal class ControlledEnvironmentEvents : AppEnvironmentEvents {

    /** 還沒交給觀察者的事件 */
    private val pending = Channel<AppEnvironmentEvent>(Channel.UNLIMITED)

    /**
     * 送出一個事件
     *
     * @param event 發生的事件
     */
    fun send(event: AppEnvironmentEvent) {
        pending.trySend(event)
    }

    /**
     * 轉送 [send] 收到的事件，直到被取消
     *
     * @param emitter 接收事件的物件
     */
    override suspend fun observe(emitter: AppEnvironmentEventEmitter) {
        for (event in pending) emitter.emit(event)
    }
}

/** 以記憶體保存、由測試通知外部變更的偏好儲存 */
internal class ControlledPreferenceStorage : PreferenceStorage {

    /** 目前保存的內容 */
    private val values = mutableMapOf<String, Any>()

    /** 還沒交給觀察者的變更通知 */
    private val changes = Channel<Unit>(Channel.UNLIMITED)

    /** 讀過值的鍵名，依讀取順序 */
    val readKeys = mutableListOf<String>()

    /** 通知內容已經被其他程式碼改變 */
    fun notifyExternalChange() {
        changes.trySend(Unit)
    }

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有時為 `null`
     */
    override fun string(key: String): String? = values[key.also { readKeys += it }] as? String

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有時為 `false`
     */
    override fun boolean(key: String): Boolean = values[key.also { readKeys += it }] as? Boolean ?: false

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有時為 0
     */
    override fun double(key: String): Double = values[key.also { readKeys += it }] as? Double ?: 0.0

    /**
     * 是否有值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    override fun hasValue(key: String): Boolean = key in values

    /**
     * 保存字串
     *
     * @param key 鍵名
     * @param value 字串
     */
    override fun setString(key: String, value: String) {
        values[key] = value
    }

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        values[key] = value
    }

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 浮點數
     */
    override fun setDouble(key: String, value: Double) {
        values[key] = value
    }

    /**
     * 每次 [notifyExternalChange] 回報一次，直到被取消
     *
     * @param emitter 接收通知的物件
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) {
        for (change in changes) emitter.emit()
    }
}

/**
 * 兩個查詢以同一個新的變更序號讀到內容，和帳本改變後兩者都重讀完成相同
 *
 * @param orderSource 訂單查詢
 * @param campaignSource 開團查詢
 * @param orders 讀到的訂單
 * @param campaigns 讀到的開團
 */
internal fun publishLedger(
    orderSource: FakeLedgerQuerySource<List<LedgerOrder>>,
    campaignSource: FakeLedgerQuerySource<List<Campaign>>,
    orders: List<LedgerOrder>,
    campaigns: List<Campaign> = emptyList(),
) {
    val changeSequence = maxOf(orderSource.nextSequence, campaignSource.nextSequence)
    orderSource.succeed(orders, changeSequence)
    campaignSource.succeed(campaigns, changeSequence)
}

/**
 * 兩個查詢以同一個新的變更序號讀完，訂單讀取失敗、開團讀到空清單
 *
 * @param orderSource 訂單查詢
 * @param campaignSource 開團查詢
 * @param failure 訂單失敗的原因
 */
internal fun publishOrderFailure(
    orderSource: FakeLedgerQuerySource<List<LedgerOrder>>,
    campaignSource: FakeLedgerQuerySource<List<Campaign>>,
    failure: PersistenceFailure = PersistenceFailure.DatabaseUnavailable,
) {
    val changeSequence = maxOf(orderSource.nextSequence, campaignSource.nextSequence)
    orderSource.fail(failure, changeSequence)
    campaignSource.succeed(emptyList(), changeSequence)
}

/**
 * 測試用的訂單，沒有商品、成本與費用，所以獲利等於收款
 *
 * @param id 訂單編號
 * @param chargedAmount 向客戶收取的金額
 * @param date 訂單日期
 * @param status 訂單狀態
 * @param categories 商品類別名稱
 * @param campaignNames 所屬的開團名稱
 * @param paymentReceiptStatus 收款進度
 * @return 客戶是 Amy 的 [LedgerOrder]
 */
internal fun makeLedgerOrder(
    id: String,
    chargedAmount: String,
    date: Instant,
    status: OrderStatus = OrderStatus.CONFIRMED,
    categories: List<String> = emptyList(),
    campaignNames: List<String> = emptyList(),
    paymentReceiptStatus: PaymentReceiptStatus = PaymentReceiptStatus.PENDING,
): LedgerOrder = LedgerOrder(
    id = id,
    customer = LedgerCustomer(name = "Amy", initials = "A", tier = CustomerTier.REGULAR),
    status = status,
    currency = CurrencyCode.TWD,
    date = date,
    items = emptyList(),
    itemCost = BigDecimal.ZERO,
    domesticShipping = BigDecimal.ZERO,
    internationalShipping = BigDecimal.ZERO,
    foreignDomesticShipping = BigDecimal.ZERO,
    chargedAmount = BigDecimal.parseString(chargedAmount),
    cardlessDeductionAmount = BigDecimal.ZERO,
    cardlessSupplementAmount = BigDecimal.ZERO,
    orderSource = "",
    categories = categories,
    paymentMethod = "",
    notes = "",
    reconciliationStatus = "",
    campaignNames = campaignNames,
    paymentReceiptStatus = paymentReceiptStatus,
    photos = emptyList(),
    mergedSourceIds = emptyList(),
    feeEntries = emptyList(),
)

/**
 * 測試用的開團，2026-05-01 開團，沒有結單日期
 *
 * @param name 開團名稱，識別碼是它加上 `-id`
 * @param status 是否仍在收單
 * @return 沒有備註的 [Campaign]
 */
internal fun makeCampaign(name: String, status: CampaignStatus = CampaignStatus.ONGOING): Campaign = Campaign(
    id = "$name-id",
    name = name,
    openDate = taipeiTime("2026-05-01T00:00:00"),
    closeDate = null,
    status = status,
    settledDate = null,
    notes = "",
)
