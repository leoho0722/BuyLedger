@file:OptIn(SharedTestingApi::class)

package com.leoho.buyledger.testing

import android.content.Context
import androidx.lifecycle.ProcessLifecycleOwner
import androidx.test.platform.app.InstrumentationRegistry
import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.AppDependencies
import com.leoho.buyledger.AppDirectories
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.platform.DeviceCalendarSource
import com.leoho.buyledger.platform.makePlatformBindings
import com.leoho.buyledger.shared.bridge.AndroidPlatformBindings
import com.leoho.buyledger.shared.bridge.SharedTestingApi
import com.leoho.buyledger.shared.bridge.ledgerAccess
import com.leoho.buyledger.shared.bridge.makeSharedEnvironment
import com.leoho.buyledger.shared.bridge.replaceLedgerAccess
import com.leoho.buyledger.shared.bridge.storeRuntime
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.debugsupport.LedgerSeeder
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.debugsupport.SeedResult
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import java.time.ZoneId
import java.util.Calendar
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds
import kotlin.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.job
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout

/**
 * 受測 App 的一個行程：正式的組裝方式，但使用測試的檔案、固定的時間與時區，平台功能由 `overrides` 決定
 *
 * @param context application context
 * @param directories App 自己的檔案所在的位置
 * @param overrides 決定平台功能使用替身或正式的實作，見 [TestInstallation.start]
 * @param faults 帳本的讀取與寫入要發生的失敗
 * @param holdsIo 是否一開始就暫停讀寫 App 自己的檔案
 * @property now App 看到的現在時間，不會前進
 * @param timeZone 一開始的時區
 */
class TestProcess(
    context: Context,
    directories: AppDirectories,
    overrides: AndroidPlatformBindings.(ActivityBridge) -> AndroidPlatformBindings,
    faults: LedgerFaults,
    holdsIo: Boolean,
    val now: Instant,
    timeZone: ZoneId,
) {

    /** 測試的工具 */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 帳本的位置 */
    private val paths = directories.ledgerPaths

    /** App、共用模組與種子資料使用的時間；三者不同時，「今天」與「本月」的判斷會不一致 */
    private val clock = FixedClock(now)

    /** 和行程同壽命的工作 */
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** 讀寫 App 自己的檔案的派送器 */
    val ioGate = GateDispatcher(Dispatchers.IO)

    /** 裝置的時區，畫面與共用模組都讀它；改變它代表使用者更改了系統的時區 */
    val timeZone = MutableStateFlow(timeZone)

    /** 取得目前 Activity 的途徑 */
    private val activityBridge = ActivityBridge()

    /** 交給共用模組的平台功能 */
    val bindings: AndroidPlatformBindings =
        makePlatformBindings(
            context = context,
            activityBridge = activityBridge,
            directories = directories,
            backend = emptyBackendSettings,
            timeZone = this.timeZone,
            processLifecycle = ProcessLifecycleOwner.get().lifecycle,
            processScope = scope,
            ioDispatcher = ioGate,
        )
            .withFixedFirstWeekday()
            .overrides(activityBridge)

    /** 這個行程的共用物件 */
    private val environment = makeSharedEnvironment(
        context = context,
        // 和正式版相同，不能自行輸入 AI 摘要的模型
        configuration = paths.toSharedConfiguration(allowsCustomAiModels = false)
            .copy(clockEpochMillis = now.toEpochMilliseconds()),
        bindings = bindings,
    )

    /** 共用畫面 Store 的執行環境，測試畫面的 Store 使用同一個，寫入失敗才會計入 App 的通知 */
    val storeRuntime: StoreRuntime = environment.storeRuntime()

    /** 直接讀寫帳本，用來準備與檢查資料；之後取代 Store 使用的物件時不受影響 */
    private val orderEdits = environment.ledgerAccess().orderEdits

    /** 和 [orderEdits] 相同，用來讀取全部訂單 */
    private val queryLoader = environment.ledgerAccess().queryLoader

    /** 和 [orderEdits] 相同，用來檢查開團 */
    private val campaignEdits = environment.ledgerAccess().campaignEdits

    /** `MainActivity` 使用的物件 */
    val dependencies: AppDependencies

    init {
        if (holdsIo) ioGate.hold()
        environment.replaceLedgerAccess(faults.applyTo(environment.ledgerAccess()))
        dependencies = AppDependencies(
            context = context,
            directories = directories,
            environment = environment,
            activityBridge = activityBridge,
            timeZone = this.timeZone,
            clock = clock,
            processLifecycle = ProcessLifecycleOwner.get().lifecycle,
            processScope = scope,
            ioDispatcher = ioGate,
        )
    }

    /**
     * 寫入種子資料，要在 [openLedger] 與開啟畫面之前呼叫；寫不進去時測試失敗
     *
     * 種子的日期由行程的時間推算，所以 [TestInstallation.start] 要傳入 [SeedFixtures.NOW] 與 [SeedFixtures.TIME_ZONE]；
     * 重新啟動之後再呼叫時不會改變內容，測試做過的修改仍在
     *
     * @param profile 種子的組合
     */
    fun seed(profile: SeedProfile) {
        val seeder = LedgerSeeder(dependencies.environment.databaseHandle(), paths.toStorageLocation(), clock)
        awaitWithTimeout(SEED_TIMEOUT) {
            val result = seeder.seed(profile)
            assertFalse(result is SeedResult.Failed, "種子資料沒有寫入：$result")
        }
    }

    /** 做完啟動準備，不顯示畫面；帳本要是完好的 */
    fun openLedger() {
        instrumentation.runOnMainSync { dependencies.session }
        awaitWithTimeout { dependencies.session.state.first { it.phase == LaunchPhase.DataAvailable } }
    }

    /**
     * 新增一筆已經收款的訂單；帳本要已經開啟
     *
     * @param id 訂單編號
     * @param customerName 客戶名稱
     */
    suspend fun addOrder(id: String, customerName: String) {
        val order = LedgerOrder(
            id = id,
            customer = LedgerCustomer(customerName, initials = customerName.take(1), tier = CustomerTier.REGULAR),
            status = OrderStatus.DELIVERED,
            currency = CurrencyCode.TWD,
            date = clock.now(),
            items = emptyList(),
            itemCost = BigDecimal.ZERO,
            domesticShipping = BigDecimal.ZERO,
            internationalShipping = BigDecimal.ZERO,
            foreignDomesticShipping = BigDecimal.ZERO,
            chargedAmount = BigDecimal.fromInt(1_000),
            cardlessDeductionAmount = BigDecimal.ZERO,
            cardlessSupplementAmount = BigDecimal.ZERO,
            orderSource = "",
            categories = emptyList(),
            paymentMethod = "",
            notes = "",
            reconciliationStatus = "",
            campaignNames = emptyList(),
            paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
            photos = emptyList(),
            mergedSourceIds = emptyList(),
            feeEntries = emptyList(),
        )
        val result = orderEdits.createOrder(OrderInput(order, photos = emptyList()))
        assertEquals(PersistenceResult.Success(OrderCreationOutcome.Created), result)
    }

    /**
     * 確認帳本裡有沒有一筆訂單
     *
     * @param id 訂單編號
     * @return 讀得到時為 `true`
     */
    suspend fun hasOrder(id: String): Boolean {
        val result = orderEdits.fetchCurrentOrder(id)
        return result is PersistenceResult.Success && result.value != null
    }

    /**
     * 讀取帳本裡全部訂單的編號
     *
     * 剛寫入之後以它為準：新的 Store 可能先收到其他畫面上一次讀到的內容
     *
     * @return 訂單編號，不保證順序
     */
    suspend fun orderIds(): Set<String> {
        val result = assertIs<PersistenceResult.Success<List<LedgerOrder>>>(queryLoader.loadOrders())
        return result.value.mapTo(mutableSetOf()) { it.id }
    }

    /**
     * 讀取帳本裡一個開團的狀態
     *
     * @param id 開團的識別碼
     * @return 開團的狀態；讀不到或沒有這個開團時為 `null`
     */
    suspend fun campaignStatus(id: String): CampaignStatus? {
        val result = campaignEdits.fetchCurrentCampaigns()
        return (result as? PersistenceResult.Success)?.value?.find { it.id == id }?.status
    }

    /** 等寫入結束並停止全部工作，之後同一組檔案才能由下一個行程開啟 */
    fun stop() {
        ioGate.release()
        instrumentation.runOnMainSync { if (dependencies.isSessionCreated) dependencies.session.close() }
        // 關閉不受取消影響，所以先等寫入結束，寫入卡住時測試才會失敗而不是一直等待
        awaitWithTimeout { environment.waitForCommits() }
        awaitWithTimeout {
            environment.close()
            scope.coroutineContext.job.cancelAndJoin()
        }
    }

    /**
     * 在測試執行緒等待，太久時失敗
     *
     * @param timeout 等待的上限
     * @param block 要等待的工作
     */
    private fun awaitWithTimeout(timeout: Duration = 10.seconds, block: suspend () -> Unit) =
        runBlocking { withTimeout(timeout) { block() } }

    /**
     * 固定一週的第一天，共用模組計算日期範圍時才不受裝置影響
     *
     * @receiver 正式的平台功能
     * @return 每週從星期日開始的平台功能
     */
    private fun AndroidPlatformBindings.withFixedFirstWeekday(): AndroidPlatformBindings = copy(
        device = device.copy(
            calendar = DeviceCalendarSource(this@TestProcess.timeZone, firstWeekday = { Calendar.SUNDAY }),
        ),
    )

    /**
     * 不會前進的時鐘，移開的帳本以它的時間命名
     *
     * @property instant 每次讀到的時間
     */
    private class FixedClock(private val instant: Instant) : Clock {

        /**
         * 讀取固定的時間
         *
         * @return 建立時指定的時間
         */
        override fun now(): Instant = instant
    }

    /** 測試共用的設定 */
    companion object {

        /** 沒有指定時的現在時間，2026 年 12 月 24 日 17:30:15 (台北) */
        val DEFAULT_NOW: Instant = Instant.parse("2026-12-24T09:30:15Z")

        /** 沒有指定時，一開始的時區 */
        val TIME_ZONE: ZoneId = ZoneId.of("Asia/Taipei")

        /** 寫入種子資料的上限；最大的一組有 300 筆訂單 */
        private val SEED_TIMEOUT = 60.seconds
    }
}
