@file:OptIn(SharedTestingApi::class)

package com.leoho.buyledger.platform

import android.content.Context
import android.content.res.Configuration
import androidx.lifecycle.ProcessLifecycleOwner
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.AppDirectories
import com.leoho.buyledger.shared.bridge.AndroidPlatformBindings
import com.leoho.buyledger.shared.bridge.AndroidSharedEnvironment
import com.leoho.buyledger.shared.bridge.SharedTestingApi
import com.leoho.buyledger.shared.bridge.makeSharedEnvironment
import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.testing.emptyBackendSettings
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.job
import kotlinx.coroutines.runBlocking
import java.io.File
import java.time.ZoneId
import java.util.Locale
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試正式的平台綁定能建立共用模組的每一個 Store */
class AndroidPlatformStoresTest {

    /** 測試的工具與受測 App */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 受測 App 的 context */
    private val context: Context = instrumentation.targetContext

    /** 這個測試自己的檔案目錄，和 App 的帳本分開 */
    private val directory = File(context.cacheDir, "AndroidPlatformStoresTest")

    /** 帳本與偏好設定的位置 */
    private val directories =
        AppDirectories(files = File(directory, "files"), noBackup = File(directory, "no_backup"))

    /** 和行程同壽命的工作 */
    private val processScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** 清掉上一次中斷時留下的檔案 */
    @BeforeTest
    fun setUp() {
        directory.deleteRecursively()
    }

    /** 結束背景的工作並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        runBlocking { processScope.coroutineContext.job.cancelAndJoin() }
        directory.deleteRecursively()
    }

    // spectra-scenario: android-app / Creating every store with the production bindings
    /** 驗證以正式的平台綁定在主執行緒建立並關閉每一個 Store，沒有回報程式寫錯的錯誤 */
    @Test
    fun makeStores_正式的平台綁定_每一個都能建立並關閉() {
        // Given
        val faultReporter = RecordingFaultReporter()
        val bindings = makeBindings(context)
        val environment = makeSharedEnvironment(
            context = context,
            configuration = directories.ledgerPaths.toSharedConfiguration(allowsCustomAiModels = false),
            // 換成會記下錯誤的，才能檢查回報的錯誤
            bindings = bindings.copy(storeFaultReporter = faultReporter),
        )
        val functionNames = AndroidSharedEnvironment::class.java.methods
            .map { it.name }
            .filter { it.startsWith("make") && it.endsWith("Store") }

        // When
        var createdNames = emptyList<String>()
        instrumentation.runOnMainSync {
            val stores = makeStores(environment)
            createdNames = stores.keys.toList()
            stores.values.forEach { it.close() }
        }
        runBlocking { environment.close() }

        // Then
        assertEquals(functionNames.sorted(), createdNames.sorted())
        // 資料庫沒有開啟，讀取失敗是預期的結果
        assertEquals(emptyList(), faultReporter.faults.filterNot { it.startsWith("${StoreFaultKind.LOAD_FAILED}") })
    }

    /** 驗證 App 使用別的語言時，正式的平台綁定仍以系統語言的地區決定一週的第一天 */
    @Test
    fun firstWeekday_App使用別的語言_依系統語言的地區() {
        // Given
        val systemFirstWeekday = firstDayOfWeek(systemLocale(context))
        // 找第一天不同的語言，用錯語言時結果才會不同
        val appLanguage = listOf(Locale.FRANCE, Locale.US).first { firstDayOfWeek(it) != systemFirstWeekday }
        val configuration = Configuration().apply { setLocale(appLanguage) }
        val defaultLocale = Locale.getDefault()

        // When
        val firstWeekday = try {
            // 個別 App 語言也會改變行程預設的語言
            Locale.setDefault(appLanguage)
            makeBindings(context.createConfigurationContext(configuration))
                .device.calendar
                .current()
                .firstWeekday
        } finally {
            Locale.setDefault(defaultLocale)
        }

        // Then
        assertEquals(systemFirstWeekday, firstWeekday)
    }

    /**
     * 建立正式的平台綁定，檔案放在這個測試的目錄
     *
     * @param context 平台能力使用的 context
     * @return 沒有設定後端的平台綁定
     */
    private fun makeBindings(context: Context): AndroidPlatformBindings = makePlatformBindings(
        context = context,
        activityBridge = ActivityBridge(),
        directories = directories,
        backend = emptyBackendSettings,
        timeZone = MutableStateFlow(ZoneId.of("Asia/Taipei")),
        processLifecycle = ProcessLifecycleOwner.get().lifecycle,
        processScope = processScope,
        ioDispatcher = Dispatchers.IO,
    )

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
            "makeFxStore" to makeFxStore(),
            "makeQuoteStore" to makeQuoteStore(),
            "makeAiSummaryStore" to makeAiSummaryStore(prompt = "摘要", providerId = "anthropic", chosenModel = null),
            "makeSettingsStore" to makeSettingsStore(appVersion = "3.0.0 (1)"),
            "makeLookupManagementStore" to makeLookupManagementStore(LookupManagementKind.CATEGORY),
            "makePaymentMethodManagementStore" to makePaymentMethodManagementStore(),
            "makeFeeItemManagementStore" to makeFeeItemManagementStore(),
            "makeOrderSourceManagementStore" to makeOrderSourceManagementStore(),
        )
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

/** 記下每一個錯誤的替身 */
private class RecordingFaultReporter : StoreFaultReporter {

    /** 收到的錯誤，每一個是種類接說明；可能從任何執行緒加入 */
    val faults = CopyOnWriteArrayList<String>()

    /**
     * 記下錯誤
     *
     * @param kind 錯誤的種類
     * @param detail 錯誤的說明
     */
    override fun report(kind: StoreFaultKind, detail: String) {
        faults += "$kind：$detail"
    }
}
