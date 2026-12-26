@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.photo.StagedPhotoPresence
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.currency.FakeCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.settings.FakePreferenceStorage
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest

/** 排序名稱時依字元順序 */
internal val formCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

/**
 * 訂單表單 Store 與它的替身
 *
 * 不用 `StoreTester`：表單狀態由整份資料推導，逐步描述每個意圖的狀態等於重寫一次組裝畫面的程式
 *
 * @property scope 測試的 scope
 * @param seed 開啟表單的方式
 * @param preferenceCurrency 保存的預設幣別；`null` 代表沒有保存
 * @property lookups 主檔的查詢；兩個表單共用同一份主檔時由測試傳入
 * @property lookupEdits 主檔的讀取與新增；兩個表單共用同一份主檔時由測試傳入
 */
internal class OrderEditHarness(
    private val scope: TestScope,
    seed: OrderEditSeed,
    preferenceCurrency: String?,
    val lookups: FakeLedgerQuerySource<LookupCatalogReadResult> = FakeLedgerQuerySource(),
    val lookupEdits: FakeLookupEdits = FakeLookupEdits(formCatalog),
) {

    /** 訂單清單的查詢 */
    val orders = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 開團清單的查詢 */
    val campaigns = FakeLedgerQuerySource<List<Campaign>>()

    /** 訂單的讀取與寫入 */
    val writes = FakeOrderWrites()

    /** 幣別清單 */
    val currencyCatalog = FakeCurrencyCatalogProvider()

    /** 還在的暫存照片路徑 */
    val existingStagedPhotos = mutableSetOf<String>()

    /** 現在時間 */
    val clock = AdjustableClock(taipeiTime("2026-05-12T10:00:42"))

    /** 收下錯誤回報 */
    val reporter = RecordingFaultReporter()

    /** 產生過的編號數 */
    private var identifierCount = 0

    /** 執行環境 */
    val runtime = scope.makeTestRuntime(reporter)

    /** 受測的 Store */
    val store: Store<OrderEditState, OrderEditIntent, OrderEditOutput>

    init {
        val storage = FakePreferenceStorage()
        if (preferenceCurrency != null) storage.values[PreferencesCodec.DEFAULT_CURRENCY_KEY] = preferenceCurrency
        store = makeOrderEditStore(
            runtime = runtime,
            seed = seed,
            orders = orders,
            campaigns = campaigns,
            lookups = lookups,
            orderEdits = writes,
            lookupEdits = lookupEdits,
            currencyCatalog = currencyCatalog,
            preferences = PreferencesRepository(storage, scope.backgroundScope),
            calendarSource = AdjustableCalendarSource(),
            stagedPhotos = StagedPhotoPresence { it in existingStagedPhotos },
            clock = clock,
            idGenerator = IdGenerator { "ID${++identifierCount}" },
            nameCollator = formCollator,
        )
    }

    /** 目前的畫面內容 */
    val content: OrderEditContent
        get() = store.state.value.content

    /** 目前的表單，沒有表單時讓測試失敗 */
    val editor: OrderEditEditor
        get() = assertNotNull(content.editor, "沒有表單，階段是 ${content.phase}")

    /** 目前的欄位 */
    val form: OrderEditForm
        get() = editor.form

    /** 目前由欄位算出的狀態 */
    val flags: OrderEditFlags
        get() = editor.flags

    /** 執行排隊中的工作 */
    fun run() {
        scope.testScheduler.runCurrent()
    }

    /**
     * 送出意圖並執行它啟動的工作
     *
     * @param intent 要送出的意圖
     */
    fun send(vararg intent: OrderEditIntent) {
        intent.forEach {
            store.send(it)
            run()
        }
    }

    /**
     * 登記一筆讀得到的訂單
     *
     * @param order 訂單
     * @param photoHashes 訂單的照片雜湊
     */
    fun register(order: LedgerOrder, vararg photoHashes: String) {
        writes.snapshots[order.id] = OrderSnapshot(order, photoHashes.map(::photoRef))
    }

    /**
     * 取走輸出
     *
     * @return 等待中的輸出
     */
    fun outputs(): List<OrderEditOutput> = store.takeOutputs()

    /**
     * 取走一則錯誤回報
     *
     * @param kind 預期的種類
     */
    fun expectFault(kind: StoreFaultKind) {
        run()
        assertEquals(kind, assertNotNull(reporter.faults.removeFirstOrNull(), "沒有回報錯誤").kind)
    }

    /** 確認沒有遺漏的寫入與錯誤，關閉後副作用全部結束 */
    fun finish() {
        run()
        assertEquals(emptyList(), store.runningCommitKeys, "還有寫入沒有結束")
        assertTrue(reporter.faults.isEmpty(), "有沒說明的錯誤回報：${reporter.faults}")
        store.close()
        run()
        assertFalse(store.hasUnfinishedEffects, "關閉後還有副作用沒有結束")
    }
}

/**
 * 建立 Store、讀好內容後執行測試，結束時檢查沒有遺漏
 *
 * @param seed 開啟表單的方式
 * @param preferenceCurrency 保存的預設幣別
 * @param configure 讀取開始之前的設定
 * @param body 測試內容
 * @return 測試結果
 */
internal fun orderEditTest(
    seed: OrderEditSeed = OrderEditSeed.New(campaignName = null),
    preferenceCurrency: String? = null,
    configure: OrderEditHarness.() -> Unit = {},
    body: OrderEditHarness.() -> Unit,
): TestResult = runTest {
    val harness = OrderEditHarness(this, seed, preferenceCurrency)
    harness.configure()
    harness.run()
    harness.body()
    harness.finish()
}

/**
 * 開啟新訂單並填好必填欄位
 *
 * @param categories 要切換選取的類別
 */
internal fun OrderEditHarness.fillRequiredFields(categories: List<String> = listOf("食品")) {
    send(OrderEditIntent.CustomerNameChanged("王小明"), OrderEditIntent.OrderSourceSelected("蝦皮"))
    categories.forEach { send(OrderEditIntent.CategorySelected(it)) }
}
