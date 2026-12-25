package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.presentation.ResidentTabActivity
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import kotlin.time.Instant

/**
 * 只給 reducer 使用的工作資料
 *
 * @property ledger 最近一次讀到的訂單與開團；還沒讀到時為 `null`
 * @property catalog 最近一次讀到的類別與付款方式主檔
 * @property moment 日期篩選與分組採用的時間與曆法；還沒讀到時為 `null`
 * @property data 依上面三者整理好的列與選項；還沒整理好時為 `null`
 * @property isLedgerReloadNeeded 最近一次讀取訂單或開團是否失敗
 * @property isLookupReloadNeeded 最近一次讀取類別或付款方式是否失敗
 * @property pendingStatusIds 單筆改狀態還沒寫完的訂單
 * @property pendingDeleteIds 刪除還沒寫完的訂單
 * @property tab 所在的分頁是否在畫面上，以及離開期間是否略過了整理
 * @property isFilterResultPending 條件改變之後，是否還在等列跟上帳本才通知父層
 * @property isDerivationFailed 最近一次整理是否失敗，包含讀不到日期脈絡而無法整理；下一次整理啟動之前，改條件時不等列跟上帳本
 */
internal data class OrderListInputs(
    val ledger: StatisticsLedger? = null,
    val catalog: OrderListCatalog = OrderListCatalog(),
    val moment: OrderListMoment? = null,
    val data: OrderListData? = null,
    val isLedgerReloadNeeded: Boolean = false,
    val isLookupReloadNeeded: Boolean = false,
    val pendingStatusIds: Set<String> = emptySet(),
    val pendingDeleteIds: Set<String> = emptySet(),
    val tab: ResidentTabActivity = ResidentTabActivity(),
    val isFilterResultPending: Boolean = false,
    val isDerivationFailed: Boolean = false,
)

/**
 * 清單用到的主檔
 *
 * @property categories 商品類別主檔的名稱
 * @property paymentMethodNames 付款方式主檔的名稱
 */
internal data class OrderListCatalog(
    val categories: List<String> = emptyList(),
    val paymentMethodNames: List<String> = emptyList(),
)

/**
 * 一次讀到的時間與曆法
 *
 * @property now 現在時間
 * @property calendarSettings 平台回報的曆法設定，時區識別碼照平台的寫法
 * @property calendar 由 [calendarSettings] 建立的日曆
 */
internal data class OrderListMoment(
    val now: Instant,
    val calendarSettings: LedgerCalendarSettings,
    val calendar: LedgerCalendar,
)
