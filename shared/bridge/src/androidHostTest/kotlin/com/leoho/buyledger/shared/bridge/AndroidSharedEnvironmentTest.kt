@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** Android App 使用的共用物件的單元測試；各個 Store 的組裝結果由 `StoreBindingsTest` 驗證 */
class AndroidSharedEnvironmentTest {

    // spectra-scenario: kmp-shared-module / Creating every store on Android
    // spectra-scenario: android-app / Verifying the Android graph
    /** 驗證每個建立 Store 的函式都能建立出各自的 Store；新增函式卻沒有列在這裡時失敗 */
    @Test
    fun makeStores_每個函式呼叫一次_都建立新的Store() = runTest {
        // Given
        val environment = makeHostEnvironment(StandardTestDispatcher(testScheduler))
        val functionNames = AndroidSharedEnvironment::class.java.methods
            .map { it.name }
            .filter { it.startsWith("make") && it.endsWith("Store") }

        // When
        val stores = makeStores(environment)

        // Then
        assertEquals(functionNames.sorted(), stores.keys.sorted())
        assertEquals(stores.size, stores.values.toSet().size)
        stores.values.forEach { it.close() }
        environment.close()
    }

    /** 驗證關閉環境時先等進行中的寫入結束，再停止背景工作，然後才返回 */
    @Test
    fun close_有進行中的寫入_等寫入結束才返回() = runTest {
        // Given
        val environment = makeHostEnvironment(StandardTestDispatcher(testScheduler))
        val backgroundJob = environment.koin
            .get<CoroutineScope>(environmentScope)
            .coroutineContext.job
        val isWriteAllowed = CompletableDeferred<Unit>()
        val store = Store(GatedWriteReducer(isWriteAllowed), environment.koin.get())
        store.send(WriteIntent.SAVE_TAPPED)
        runCurrent()

        // When
        val closing = launch { environment.close() }
        runCurrent()
        val wasWaitingForWrite = closing.isActive && backgroundJob.isActive
        isWriteAllowed.complete(Unit)
        closing.join()

        // Then
        assertTrue(wasWaitingForWrite, "寫入還沒結束，環境就已經關閉")
        assertEquals(WriteState(isSaved = true), store.state.value)
        assertFalse(backgroundJob.isActive)
        store.close()
    }

    /** 驗證等待寫入時呼叫端被取消，仍會停止背景工作才返回 */
    @Test
    fun close_等待寫入時呼叫端取消_仍然做完() = runTest {
        // Given
        val environment = makeHostEnvironment(StandardTestDispatcher(testScheduler))
        val backgroundJob = environment.koin
            .get<CoroutineScope>(environmentScope)
            .coroutineContext.job
        val isWriteAllowed = CompletableDeferred<Unit>()
        val store = Store(GatedWriteReducer(isWriteAllowed), environment.koin.get())
        store.send(WriteIntent.SAVE_TAPPED)
        runCurrent()
        val closing = launch { environment.close() }
        runCurrent()

        // When
        closing.cancel()
        runCurrent()
        val wasWaitingForWrite = !closing.isCompleted
        isWriteAllowed.complete(Unit)
        closing.join()

        // Then
        assertTrue(wasWaitingForWrite, "呼叫端取消後沒有等寫入結束")
        assertFalse(backgroundJob.isActive, "呼叫端取消後背景工作還在執行")
        store.close()
    }

    /** 驗證測試取代讀寫的物件之後，查詢與 Store 取得取代的那一個，先取出的物件不受影響 */
    @OptIn(SharedTestingApi::class)
    @Test
    fun replaceLedgerAccess_建立Store之前_查詢與寫入使用取代的物件() = runTest {
        // Given
        val environment = makeHostEnvironment(StandardTestDispatcher(testScheduler))
        val original = environment.ledgerAccess()
        val queryLoader = CountingQueryLoader(original.queryLoader)
        val orderEdits = object : OrderEdits by original.orderEdits {}

        // When
        environment.replaceLedgerAccess(original.copy(queryLoader = queryLoader, orderEdits = orderEdits))
        environment.koin
            .get<LedgerQueries>()
            .orders.results
            .first()

        // Then
        assertTrue(queryLoader.orderLoadCount.get() > 0, "查詢沒有使用取代的讀取方式")
        assertSame<OrderEdits>(orderEdits, environment.koin.get<OrderEdits>())
        assertSame(original.campaignEdits, environment.koin.get<CampaignEdits>())
        assertNotSame<OrderEdits>(orderEdits, original.orderEdits)
        environment.close()
    }

    /**
     * 每個建立 Store 的函式各呼叫一次；識別碼不存在也能建立
     *
     * @param environment 要檢查的環境
     * @return 函式名稱與它建立的 Store
     */
    private fun makeStores(environment: AndroidSharedEnvironment): Map<String, Store<*, *, *>> = with(environment) {
        mapOf(
            "makeAppSessionStore" to makeAppSessionStore(PreparingLaunchPreparer()),
            "makeDashboardStore" to makeDashboardStore(),
            "makeOrderListStore" to makeOrderListStore(),
            "makeOrderDetailStore" to makeOrderDetailStore(orderId = "order"),
            "makeOrderEditStore" to makeOrderEditStore(OrderEditSeed.Existing(orderId = "order")),
            "makeOrderMergeStore" to makeOrderMergeStore(primaryId = "order"),
            "makeCampaignListStore" to makeCampaignListStore(),
            "makeCampaignDetailStore" to makeCampaignDetailStore(campaignId = "campaign", isShowingUnpaidOnly = false),
            "makeCampaignEditFormStore" to makeCampaignEditFormStore(campaignId = null),
            "makeCustomersStore" to makeCustomersStore(),
            "makeInsightsStore" to makeInsightsStore(),
            "makeFXStore" to makeFXStore(),
            "makeQuoteStore" to makeQuoteStore(),
            "makeAISummaryStore" to makeAISummaryStore(prompt = "摘要", providerId = "anthropic", chosenModel = "model"),
            "makeSettingsStore" to makeSettingsStore(appVersion = "3.0.0 (1)"),
            "makeLookupManagementStore" to makeLookupManagementStore(LookupManagementKind.CATEGORY),
            "makePaymentMethodManagementStore" to makePaymentMethodManagementStore(),
            "makeFeeItemManagementStore" to makeFeeItemManagementStore(),
            "makeOrderSourceManagementStore" to makeOrderSourceManagementStore(),
        )
    }
}

/**
 * 記下讀取訂單的次數
 *
 * @property delegate 實際讀取的物件
 */
private class CountingQueryLoader(private val delegate: LedgerQueryLoader) : LedgerQueryLoader by delegate {

    /** 讀取訂單的次數；可能從任何執行緒增加 */
    val orderLoadCount = AtomicInteger()

    /**
     * 記下次數再讀取
     *
     * @return 讀取的結果
     */
    override suspend fun loadOrders(): PersistenceResult<List<LedgerOrder>> {
        orderLoadCount.incrementAndGet()
        return delegate.loadOrders()
    }
}

/** 停在準備中的啟動準備 */
private class PreparingLaunchPreparer : AppLaunchPreparer {

    /**
     * 第一個畫面使用的結果
     *
     * @return 還在準備
     */
    override fun currentReadiness(): LaunchReadiness = LaunchReadiness.Preparing(isUpdatingData = false)

    /**
     * 不送出結果，等到取消
     *
     * @param emitter 不使用
     */
    override suspend fun prepare(emitter: LaunchReadinessEmitter) {
        awaitCancellation()
    }

    /**
     * 沒有需要處置的情況
     *
     * @param resolutionCode 不使用
     * @param explanation 不使用
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) = Unit
}

/**
 * 只有一次寫入的畫面狀態
 *
 * @property isSaved 寫入是否已經完成
 */
private data class WriteState(val isSaved: Boolean)

/** 只有一次寫入的畫面意圖 */
private enum class WriteIntent {

    /** 使用者要求儲存 */
    SAVE_TAPPED,

    /** 寫入結束 */
    SAVE_FINISHED,
}

/** 辨識寫入的鍵 */
private data object WriteKey : EffectKey

/**
 * 寫入會停住，直到測試放行
 *
 * @property isWriteAllowed 完成後寫入才結束
 */
private class GatedWriteReducer(private val isWriteAllowed: CompletableDeferred<Unit>) :
    Reducer<WriteState, WriteIntent, Unit> {

    /**
     * 一開始的狀態
     *
     * @return 還沒有儲存
     */
    override fun initialState(): WriteState = WriteState(isSaved = false)

    /**
     * 要求儲存時啟動寫入，寫入結束時記下已儲存
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態與要啟動的寫入
     */
    override fun reduce(state: WriteState, intent: WriteIntent): Next<WriteState, WriteIntent, Unit> = when (intent) {
        WriteIntent.SAVE_TAPPED -> Next(state, effects = listOf(makeWrite()))
        WriteIntent.SAVE_FINISHED -> Next(state.copy(isSaved = true))
    }

    /**
     * 建立等待放行的寫入
     *
     * @return 結束時回報 [WriteIntent.SAVE_FINISHED] 的寫入
     */
    private fun makeWrite(): Effect<WriteIntent> =
        Effect.Commit(key = WriteKey, failureIntent = WriteIntent.SAVE_FINISHED) {
            isWriteAllowed.await()
            CommitResult.Completed(WriteIntent.SAVE_FINISHED)
        }
}
