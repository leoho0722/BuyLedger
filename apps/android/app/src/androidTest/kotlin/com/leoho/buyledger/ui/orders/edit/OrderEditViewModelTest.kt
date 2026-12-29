package com.leoho.buyledger.ui.orders.edit

import android.net.Uri
import android.os.Bundle
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.CreationExtras
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.platform.StagedPhotoWriter
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditContent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.navigation.OrderFormOpening
import com.leoho.buyledger.ui.orders.makePickablePhotos
import com.leoho.buyledger.ui.orders.stagedFiles
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.job
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.withTimeoutOrNull
import java.io.File
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/** 測試由保存的草稿開啟訂單表單，以及表單關閉時還沒匯入的照片；不顯示畫面 */
class OrderEditViewModelTest {

    /** 測試的工具 */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("OrderEditViewModelTest")

    /** 新增訂單開始寫入之前等待的關卡 */
    private val gate = TestGate()

    /** 開始寫第二張照片之前等待的關卡，這時第一張已經寫好 */
    private val secondPhotoGate = TestGate()

    /** 產生過的照片識別碼數量 */
    private val photoCount = AtomicInteger()

    /** 寫入暫存目錄的物件，和 App 使用相同的目錄 */
    private val photoWriter = StagedPhotoWriter(
        stagingDirectory = File(installation.paths.toStorageLocation().photoStagingDirectory),
        contentResolver = instrumentation.targetContext.contentResolver,
        makeId = {
            val number = photoCount.incrementAndGet()
            // 每張照片先產生識別碼才開始寫檔
            if (number == 2) runBlocking { secondPhotoGate.await() }
            "photo-$number"
        },
        ioDispatcher = Dispatchers.IO,
    )

    /** 保存表單的 ViewModel，清除時代表表單關閉 */
    private val viewModelStore = ViewModelStore()

    /** 表單送出的每一個輸出，只在主執行緒使用 */
    private val outputs = mutableListOf<OrderEditOutput>()

    /** 執行中的行程 */
    private lateinit var process: TestProcess

    /** 關閉表單並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        closeForm()
        gate.release()
        secondPhotoGate.release()
        installation.delete()
    }

    // spectra-scenario: android-app / The stored draft cannot be read
    /** 驗證草稿的版本不支援時，以訂單保存的內容開啟，並要求說明一次 */
    @Test
    fun open_草稿的版本不支援_顯示保存的內容並說明一次() {
        // Given
        startProcess(SeedProfile.MINIMAL_ORDERS)
        val opening = OrderFormOpening.Existing(SeedFixtures.Orders.MINIMAL_TODAY)
        val edited = openForm(opening)
        edited.awaitPhase(OrderEditPhase.Editing)
        onMain { edited.store.send(OrderEditIntent.NotesChanged("客人要禮盒")) }
        val draft = edited.readDraft()
        val unsupported = draft.replaceFirst(Regex(""""version":\d+"""), """"version":999""")
        closeForm()

        // When
        val restored = openForm(opening, makeSavedForm(unsupported))
        val content = restored.awaitPhase(OrderEditPhase.Editing)
        val isLostAtFirst = restored.isDraftLost.value
        onMain { restored.acknowledgeLostDraft() }

        // Then
        assertTrue(draft != unsupported, "草稿裡沒有版本")
        assertEquals("", content.editor?.form?.notes)
        assertEquals(true to false, isLostAtFirst to restored.isDraftLost.value)
    }

    // spectra-scenario: android-app / The process ended while a new order was being saved
    /** 驗證儲存途中行程終止但訂單已經寫入時，回來之後直接結束，而且只有一筆 */
    @Test
    fun open_儲存途中終止而且已經寫入_直接結束而且只有一筆() {
        // Given
        gate.hold()
        startProcess(
            SeedProfile.LOOKUPS_ONLY,
            LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.ORDER_CREATION, times = 0, gate = gate)),
        )
        val draft = saveNewOrder()
        restartProcess()

        // When
        val restored = openForm(OrderFormOpening.New(campaignName = null), makeSavedForm(draft))
        restored.awaitPhase(OrderEditPhase.Saved)
        onMain { restored.deliverOutputs() }

        // Then
        val created = assertIs<OrderEditOutput.OrderCreated>(outputs.single())
        assertEquals(setOf(created.orderId), readOrderIds())
    }

    // spectra-scenario: android-app / The process ended before a new order was written
    /** 驗證儲存途中行程終止而且沒有寫入時，回來之後輸入還在、不會自己儲存，再儲存只有一筆 */
    @Test
    fun open_儲存途中終止而且沒有寫入_輸入還在而且再儲存只有一筆() {
        // Given
        gate.hold()
        startProcess(
            SeedProfile.LOOKUPS_ONLY,
            LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.ORDER_CREATION, gate = gate)),
        )
        val draft = saveNewOrder()
        restartProcess()

        // When
        val restored = openForm(OrderFormOpening.New(campaignName = null), makeSavedForm(draft))
        val content = restored.awaitPhase(OrderEditPhase.Editing)
        val orderIdsBeforeSaving = readOrderIds()
        onMain { restored.store.send(OrderEditIntent.SaveTapped) }
        restored.awaitPhase(OrderEditPhase.Saved)

        // Then
        assertEquals(CUSTOMER_NAME, content.editor?.form?.customerName)
        assertEquals(emptySet(), orderIdsBeforeSaving)
        assertEquals(1, readOrderIds().size)
    }

    /** 驗證行程終止之前還沒匯入的照片，在表單讀好之後加入 */
    @Test
    fun open_還有沒匯入的照片_讀好之後加入表單() {
        // Given
        startProcess(SeedProfile.MINIMAL_ORDERS)
        val uris = installation.makePickablePhotos(count = 2).map { Uri.fromFile(it) }

        // When
        val restored = openForm(
            OrderFormOpening.Existing(SeedFixtures.Orders.MINIMAL_TODAY),
            makeSavedForm(draft = null, pendingPhotos = uris),
        )
        val content = restored.await("加入兩張照片") {
            it.editor
                ?.photos
                ?.photos
                ?.size == 2
        }

        // Then
        assertFalse(content.editor?.photos?.isImporting ?: true, "匯入還沒結束")
        assertEquals(listOf("photo-1.jpg", "photo-2.jpg"), installation.stagedFiles.map { it.name })
    }

    // spectra-scenario: android-app / The form closes while a photo is imported
    /** 驗證寫好第一張照片之後關閉表單，匯入結束後暫存目錄沒有留下檔案 */
    @Test
    fun close_照片還在匯入_暫存目錄沒有留下檔案() {
        // Given
        startProcess(SeedProfile.MINIMAL_ORDERS)
        val form = openForm(OrderFormOpening.Existing(SeedFixtures.Orders.MINIMAL_TODAY))
        form.awaitPhase(OrderEditPhase.Editing)
        val importing = form.viewModelScope.coroutineContext.job
        secondPhotoGate.hold()
        val uris = installation.makePickablePhotos(count = 2).map { Uri.fromFile(it) }
        onMain { form.importPhotos(uris) }
        await { while (secondPhotoGate.waitingCount == 0) delay(POLLING) }
        val stagedNamesBeforeClosing = installation.stagedFiles.map { it.name }

        // When
        closeForm()
        secondPhotoGate.release()
        await { importing.join() }

        // Then
        assertEquals(listOf("photo-1.jpg"), stagedNamesBeforeClosing)
        assertEquals(emptyList(), installation.stagedFiles)
    }

    /**
     * 開始一個有種子資料的行程，並開啟帳本
     *
     * @param profile 種子的組合
     * @param faults 帳本的讀取與寫入要發生的失敗
     */
    private fun startProcess(profile: SeedProfile, faults: LedgerFaults = LedgerFaults()) {
        process = start(faults)
        process.seed(profile)
        process.openLedger()
    }

    /** 模擬行程終止：關閉表單、放行等待中的寫入，再以相同的檔案開始新的行程 */
    private fun restartProcess() {
        // 先關閉，寫入的結果才不會送到舊的表單
        closeForm()
        gate.release()
        installation.stop()
        process = start(LedgerFaults())
        process.openLedger()
    }

    /**
     * 以平台功能的替身與種子的時間開始行程
     *
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 還沒開啟帳本的行程
     */
    private fun start(faults: LedgerFaults): TestProcess = installation.start(
        overrides = { withFakePlatform() },
        faults = faults,
        now = SeedFixtures.NOW,
        timeZone = SeedFixtures.TIME_ZONE,
    )

    /**
     * 填好新訂單並儲存，停在寫入之前
     *
     * @return 這時保存的草稿
     */
    private fun saveNewOrder(): String {
        val form = openForm(OrderFormOpening.New(campaignName = null))
        form.awaitPhase(OrderEditPhase.Editing)
        onMain {
            form.store.send(OrderEditIntent.CustomerNameChanged(CUSTOMER_NAME))
            form.store.send(OrderEditIntent.OrderSourceSelected(SeedFixtures.Lookups.COMMUNITY))
            form.store.send(OrderEditIntent.CategorySelected(SeedFixtures.Lookups.CATEGORIES.first()))
            form.store.send(OrderEditIntent.SaveTapped)
        }
        form.awaitPhase(OrderEditPhase.Saving)
        return form.readDraft()
    }

    /**
     * 開啟表單
     *
     * @param opening 開啟表單的方式
     * @param savedForm 系統保存的表單內容；第一次開啟時為 `null`
     * @return 表單的 ViewModel
     */
    private fun openForm(opening: OrderFormOpening, savedForm: Bundle? = null): OrderEditViewModel = onMain {
        val factory = viewModelFactory {
            initializer {
                OrderEditViewModel(
                    opening = opening,
                    makeStore = process.dependencies.environment::makeOrderEditStore,
                    handleOutput = { outputs += it },
                    savedStateHandle = SavedStateHandle(mapOf("orderForm" to savedForm)),
                    photoWriter = photoWriter,
                )
            }
        }
        ViewModelProvider.create(viewModelStore, factory, CreationExtras.Empty)["form", OrderEditViewModel::class]
    }

    /** 關閉開著的表單 */
    private fun closeForm() = onMain { viewModelStore.clear() }

    /**
     * 組成系統保存的表單內容，名稱和 [OrderEditViewModel] 保存時相同
     *
     * @param draft 草稿的文字；表單還沒讀好時為 `null`
     * @param pendingPhotos 還沒匯入的照片
     * @return 交給下一個行程的內容
     */
    private fun makeSavedForm(draft: String?, pendingPhotos: List<Uri> = emptyList()): Bundle = Bundle().apply {
        putString("draft", draft)
        putStringArrayList("pendingPhotos", pendingPhotos.mapTo(ArrayList()) { it.toString() })
    }

    /**
     * 讀取這時會保存的草稿
     *
     * @receiver 讀好內容的表單
     * @return 草稿的文字
     */
    private fun OrderEditViewModel.readDraft(): String = assertNotNull(store.state.value.draft).encoded()

    /**
     * 等到表單進入一個階段
     *
     * @receiver 開著的表單
     * @param phase 要等的階段
     * @return 這時的內容
     */
    private fun OrderEditViewModel.awaitPhase(phase: OrderEditPhase): OrderEditContent =
        await("進入 $phase") { it.phase == phase }

    /**
     * 等到表單的內容符合條件
     *
     * @receiver 開著的表單
     * @param description 等待的事，太久時顯示
     * @param condition 要符合的條件
     * @return 符合條件的內容
     */
    private fun OrderEditViewModel.await(
        description: String,
        condition: (OrderEditContent) -> Boolean,
    ): OrderEditContent {
        val state = runBlocking { withTimeoutOrNull(TIMEOUT) { store.state.first { condition(it.content) } } }
        return assertNotNull(state, "沒有$description，停在 ${store.state.value.content.phase}").content
    }

    /**
     * 讀取帳本裡的訂單
     *
     * @return 每一筆的編號
     */
    private fun readOrderIds(): Set<String> = await { process.orderIds() }

    /**
     * 在測試執行緒等待，太久時失敗
     *
     * @param T 結果的型別
     * @param block 要等待的工作
     * @return [block] 的結果
     */
    private fun <T> await(block: suspend () -> T): T = runBlocking { withTimeout(TIMEOUT) { block() } }

    /**
     * 在主執行緒執行
     *
     * @param T 結果的型別
     * @param block 要執行的工作
     * @return [block] 的結果
     */
    private fun <T> onMain(block: () -> T): T {
        var result: Result<T>? = null
        // 直接在主執行緒丟出例外會結束整個測試行程
        instrumentation.runOnMainSync { result = runCatching(block) }
        return checkNotNull(result).getOrThrow()
    }

    /** 測試共用的內容 */
    private companion object {

        /** 新訂單的客戶名稱 */
        const val CUSTOMER_NAME = "王小明"

        /** 等待的上限 */
        val TIMEOUT = 10.seconds

        /** 再檢查一次條件之前等待的時間 */
        val POLLING = 20.milliseconds
    }
}
