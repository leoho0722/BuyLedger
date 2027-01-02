package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.BackendAIService
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.IntegrityCheckResult
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.LedgerQueryResult
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.migration.OpenLedgerResult
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import org.koin.mp.KoinPlatform
import platform.Foundation.NSFileManager
import platform.Foundation.NSTemporaryDirectory
import platform.Foundation.NSUUID
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotEquals
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** Swift 入口函式的單元測試；全域容器在同一個行程只能建立一次，相關斷言都放在同一個測試 */
class SharedEntryPointsTest {

    // spectra-scenario: kmp-shared-module / Calling the entry function twice
    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    /** 驗證第二次呼叫回傳失敗結果、全域容器仍可取用而且含有 iOS 的綁定，獨立環境不影響它 */
    @Test
    fun initKoin_呼叫兩次_第二次回傳已建立而且容器仍可使用() = runTest {
        // Given
        val fixedMillis = 1_700_000_000_000L

        // When
        val results = listOf(
            initKoin(makeConfiguration(), makeBindings()),
            initKoin(makeConfiguration(clockEpochMillis = 1), makeBindings()),
        )
        val environment = makeSharedEnvironment(makeConfiguration(clockEpochMillis = fixedMillis), makeBindings())

        // Then
        assertEquals(listOf(SharedStartResult.STARTED, SharedStartResult.ALREADY_STARTED), results)
        assertEquals(fixedMillis, environment.clock().now().toEpochMilliseconds())
        val appTime = appSharedEnvironment().clock().now().toEpochMilliseconds()
        assertFalse(appTime in setOf(1, fixedMillis), "App 的時鐘被其他設定改變：$appTime")
        assertIs<LocalizedStandardNameCollator>(KoinPlatform.getKoin().get<NameCollator>())
        // App 用到的物件都在全域容器取得到；只取得物件，不會建立資料庫
        appSharedEnvironment().run {
            launchLedger()
            migrationLedger()
            ledgerReset()
            makeLegacyImportSession()
            orderLedger()
            campaignLedger()
            lookupLedger()
            currencyCache()
            ledgerInspector()
            primarySwitchJournal()
            photoStagingDirectory()
            close()
        }
    }

    // spectra-scenario: kmp-shared-module / A shared function needs the current time
    /** 驗證兩個獨立環境各自回傳自己的時間 */
    @Test
    fun makeSharedEnvironment_不同的固定時間_各自回傳自己的時間() {
        // Given
        val environments = listOf(1_000L, 2_000L).map {
            makeSharedEnvironment(makeConfiguration(clockEpochMillis = it), makeBindings())
        }

        // When
        val times = environments.map { it.clock().now().toEpochMilliseconds() }

        // Then
        assertEquals(listOf(1_000L, 2_000L), times)
    }

    /** 驗證資料庫建立在設定的目錄，關閉環境之後連線也關閉 */
    @OptIn(LedgerLifecycleApi::class, ExperimentalForeignApi::class)
    @Test
    fun close_資料庫已開啟_關閉連線() = runTest {
        // Given
        val directory = NSTemporaryDirectory() + NSUUID().UUIDString
        val configuration = makeConfiguration().copy(
            databaseDirectory = directory,
            photosDirectory = "$directory/photos",
        )
        val platformModule = iosPlatformModule(makeBindings())
        val koin = makeIsolatedKoin(configuration, listOf(platformModule))
        val handle = koin.get<DatabaseHandle>()
        assertEquals(CreateDatabaseResult.Created, handle.create(koin.get<LedgerStorageLocation>()))
        assertEquals(IntegrityCheckResult.PASSED, handle.checkIntegrity())

        // When
        SharedEnvironment(koin).close()

        // Then
        assertEquals(IntegrityCheckResult.DATABASE_UNAVAILABLE, handle.checkIntegrity())
        assertNotEquals(emptyList<Any?>(), NSFileManager.defaultManager.contentsOfDirectoryAtPath(directory, null))
        NSFileManager.defaultManager.removeItemAtPath(directory, null)
    }

    /** 驗證帳本查詢的讀取跑在環境的範圍裡，關閉環境後範圍結束，訂閱者沒有收到因為關閉而重讀的結果 */
    @OptIn(LedgerLifecycleApi::class, ExperimentalForeignApi::class)
    @Test
    fun close_帳本查詢有訂閱者_讀取停止() = runTest {
        // Given
        val directory = NSTemporaryDirectory() + NSUUID().UUIDString
        val configuration = makeConfiguration().copy(
            databaseDirectory = directory,
            photosDirectory = "$directory/photos",
        )
        val koin = makeIsolatedKoin(configuration, listOf(iosPlatformModule(makeBindings())))
        val handle = koin.get<DatabaseHandle>()
        assertEquals(CreateDatabaseResult.Created, handle.create(koin.get<LedgerStorageLocation>()))
        val results = mutableListOf<LedgerQueryResult<List<LedgerOrder>>>()
        val firstResult = CompletableDeferred<Unit>()
        backgroundScope.launch {
            koin.get<LedgerQueries>().orders.results.collect {
                results += it
                firstResult.complete(Unit)
            }
        }
        firstResult.await()
        val queryJob = koin.get<CoroutineScope>(environmentScope).coroutineContext.job
        assertTrue(queryJob.children.any(), "讀取沒有跑在環境的範圍裡")

        // When
        SharedEnvironment(koin).close()

        // Then
        assertTrue(queryJob.isCompleted)
        assertEquals(listOf(true), results.map { it.content is PersistenceResult.Success })
        NSFileManager.defaultManager.removeItemAtPath(directory, null)
    }

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /** 驗證遷移用的物件都取得到，狀態與移開各只有一個，每次匯入都是新的 */
    @Test
    fun migrationLedger_獨立環境_取得遷移用的物件() = runTest {
        // Given
        val environment = makeSharedEnvironment(makeConfiguration(), makeBindings())

        // When
        val sessions = List(2) { environment.makeLegacyImportSession() }

        // Then
        assertEquals(OpenLedgerResult.Missing, environment.migrationLedger().open())
        assertSame(environment.migrationLedger(), environment.migrationLedger())
        assertSame(environment.ledgerReset(), environment.ledgerReset())
        assertSame(environment.primarySwitchJournal(), environment.primarySwitchJournal())
        assertNotSame(sessions.first(), sessions.last())
    }

    // spectra-scenario: android-app / The iOS entry point
    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /** 驗證一個環境的每個取得函式都建得起物件，每個畫面的 Store 都能建立與關閉，而且沒有回報程式錯誤 */
    @Test
    fun makeSharedEnvironment_每個取得函式_都能建立物件() = runTest {
        // Given
        val reporter = RecordingStoreFaultReporter()
        val environment = makeSharedEnvironment(makeConfiguration(), makeBindings(reporter))

        // When
        environment.run {
            clock()
            launchLedger()
            migrationLedger()
            ledgerReset()
            makeLegacyImportSession()
            orderLedger()
            campaignLedger()
            lookupLedger()
            currencyCache()
            ledgerInspector()
            primarySwitchJournal()
            photoNormalizationSpec()
            photoStagingDirectory()
            makeCustomersStore().close()
            makeAISummaryStore(prompt = "摘要", providerId = "anthropic", chosenModel = "model").close()
            makeSettingsStore(appVersion = "3.0.0 (1)", legacyData = LegacyDataState.IMPORTED).close()
            makeDashboardStore().close()
            makeInsightsStore().close()
            makeFXStore().close()
            makeQuoteStore().close()
            LookupManagementKind.entries.forEach { makeLookupManagementStore(it).close() }
            makePaymentMethodManagementStore().close()
            makeFeeItemManagementStore().close()
            makeOrderSourceManagementStore().close()
            makeCampaignListStore(windowId = "window").close()
            makeCampaignDetailStore(windowId = "window", campaignId = "campaign", isShowingUnpaidOnly = false).close()
            makeCampaignEditFormStore(windowId = "window", campaignId = null).close()
            makeAppSessionStore(PreparingLaunchPreparer).close()
            makeOrderListStore().close()
            makeOrderDetailStore(orderId = "order").close()
            makeOrderMergeStore(primaryId = "order").close()
            makeOrderEditStore(OrderEditSeed.Existing("order")).close()
            close()
        }

        // Then
        assertEquals(emptyList(), reporter.kinds.filter { it.isProgrammingError })
    }

    /** 驗證後端的 AI 能力是 App 傳入的實作 */
    @Test
    fun iosPlatformModule_後端AI能力_取得App傳入的實作() {
        // Given
        val capabilities = MockCapabilities()
        val platformModule = iosPlatformModule(makeBindings(capabilities = capabilities))

        // When
        val koin = makeIsolatedKoin(makeConfiguration(), listOf(platformModule))

        // Then
        assertSame<Any>(capabilities, koin.get<BackendAIService>())
    }

    // spectra-scenario: kmp-shared-module / Two environments with their own reporter
    /** 驗證第一個環境的 Store 出錯時，只有第一個環境的回報物件收到 */
    @Test
    fun makeSharedEnvironment_兩個回報物件_錯誤只送到自己的環境() {
        // Given
        val reporters = List(2) { RecordingStoreFaultReporter() }
        val environments = reporters.map {
            makeSharedEnvironment(makeConfiguration(), makeBindings(it))
        }

        // When
        Store(ThrowingReducer, environments.first().storeRuntime()).send(Unit)

        // Then
        assertEquals(
            listOf(listOf(StoreFaultKind.REDUCER_FAILED), emptyList()),
            reporters.map { it.kinds.toList() },
        )
    }

    /** 驗證一個環境只有一個畫面執行環境，不同環境各有自己的 */
    @Test
    fun storeRuntime_兩個環境_各自只有一個() {
        // Given
        val environments = List(2) {
            makeSharedEnvironment(makeConfiguration(), makeBindings())
        }

        // When
        val runtimes = environments.map { it.storeRuntime() }

        // Then
        assertSame(runtimes.first(), environments.first().storeRuntime())
        assertNotSame(runtimes.first(), runtimes.last())
    }
}

/** 一直停在準備中的啟動準備 */
private object PreparingLaunchPreparer : AppLaunchPreparer {

    /**
     * 回報還在判斷
     *
     * @return 準備中的結果
     */
    override fun currentReadiness(): LaunchReadiness = LaunchReadiness.Preparing(isUpdatingData = false)

    /**
     * 不送出任何結果，等到被取消
     *
     * @param emitter 不使用
     */
    override suspend fun prepare(emitter: LaunchReadinessEmitter): Unit = awaitCancellation()

    /**
     * 沒有可執行的處置
     *
     * @param resolutionCode 不使用
     * @param explanation 不使用
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) = Unit
}

/** 處理意圖一定丟出例外的 reducer */
private object ThrowingReducer : Reducer<Unit, Unit, Unit> {

    /** 沒有內容的初始狀態 */
    override fun initialState() = Unit

    /**
     * 一律丟出例外
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 不會返回
     * @throws IllegalStateException 一律丟出
     */
    override fun reduce(state: Unit, intent: Unit): Next<Unit, Unit, Unit> = error("測試的故障")
}
