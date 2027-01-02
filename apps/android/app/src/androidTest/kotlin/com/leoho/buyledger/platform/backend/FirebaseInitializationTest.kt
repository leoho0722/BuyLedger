@file:OptIn(SharedTestingApi::class)

package com.leoho.buyledger.platform.backend

import android.content.Context
import android.content.pm.PackageManager
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.google.firebase.FirebaseApp
import com.google.firebase.provider.FirebaseInitProvider
import com.leoho.buyledger.platform.makeNetworkBindings
import com.leoho.buyledger.platform.telemetry.DeviceTelemetryCollector
import com.leoho.buyledger.platform.telemetry.FirebaseTelemetrySdk
import com.leoho.buyledger.shared.bridge.SharedTestingApi
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.data.CurrencyMetadataRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.testing.withMockPlatform
import com.leoho.buyledger.ui.orders.waitForOrderCount
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import java.io.File
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** 測試不需要後端，而且使用者沒有同意收集紀錄時，不初始化 Firebase */
class FirebaseInitializationTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 受測 App 的 context */
    private val context: Context = InstrumentationRegistry.getInstrumentation().targetContext

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("FirebaseInitializationTest")

    /** 目前的畫面 */
    private var screen: ScreenDriver? = null

    /** 關閉畫面，並刪除測試建立的檔案與 FirebaseApp */
    @AfterTest
    fun tearDown() {
        screen?.close()
        installation.delete()
        FirebaseApp.getApps(context).forEach { it.delete() }
    }

    /** 驗證合併後的 manifest 沒有 Firebase 的 provider，系統建立行程時不會自動初始化 */
    @Test
    fun manifest_合併之後_沒有自動初始化Firebase的provider() {
        // When
        val info = context.packageManager.getPackageInfo(context.packageName, PackageManager.GET_PROVIDERS)

        // Then
        assertFalse(info.providers.orEmpty().any { it.name == FirebaseInitProvider::class.java.name })
    }

    // spectra-scenario: backend-client-access / A user who declined the collection reads exchange rates
    /**
     * 驗證 App Check 使用自己的 FirebaseApp，不建立預設的那一個，也沒有裝上當機處理器或留下當機紀錄的目錄
     *
     * Analytics 與 Performance 有沒有啟動，從外部看不出來，升級時要讀它們的原始碼
     */
    @Test
    fun makeAppCheck_建立之後_沒有預設的FirebaseApp也沒有啟動Crashlytics() {
        // Given
        val crashHandler = Thread.getDefaultUncaughtExceptionHandler()
        context.deleteSharedPreferences(DEBUG_SECRETS_NAME)

        // When
        makeAppCheck(context, unreachableBackend.firebase)
        waitForDebugSecret()

        // Then
        val names = FirebaseApp.getApps(context).map { it.name }
        assertEquals(1, names.size)
        assertFalse(FirebaseApp.DEFAULT_APP_NAME in names)
        assertSame(crashHandler, Thread.getDefaultUncaughtExceptionHandler())
        assertFalse(File(context.filesDir, ".crashlytics.v3").exists())
    }

    // spectra-scenario: telemetry-transparency / The Android app is used before the choice or after declining
    /** 驗證還沒選擇或不同意時，正式的實作不建立 FirebaseApp；同意之後才建立的情形只有 release 才有，以 JVM 測試驗證 */
    @Test
    fun applyConsent_沒有同意_沒有初始化Firebase() {
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
        for (consent in listOf(TelemetryConsent.UNDECIDED, TelemetryConsent.DENIED)) {
            // Given
            val warnings = CopyOnWriteArrayList<String>()
            val telemetry = DeviceTelemetryCollector(
                sdk = FirebaseTelemetrySdk(context, unreachableBackend.firebase),
                scope = scope,
                logWarning = { warnings += it },
            )

            // When
            InstrumentationRegistry.getInstrumentation().runOnMainSync { telemetry.start(savedConsent = consent) }
            runBlocking { telemetry.applyConsent(consent) }

            // Then
            assertEquals(emptyList(), FirebaseApp.getApps(context), "$consent")
            assertTrue(warnings.isEmpty(), "$consent")
        }
    }

    // spectra-scenario: backend-client-access / The Android app is started and only the ledger is used
    /** 驗證設定齊全、幣別清單還有效時，啟動後只看帳本不會初始化 Firebase */
    @Test
    fun launch_幣別清單還有效而且只看訂單_沒有初始化Firebase() {
        // Given
        val refreshResults = CopyOnWriteArrayList<CurrencyRefreshResult>()
        val network = makeNetworkBindings(context, makeHttpEngine(), unreachableBackend, Dispatchers.IO)
        val process = installation.start(
            overrides = {
                withMockPlatform().copy(
                    network = network.copy(
                        makeCurrencyCatalog = { repository, clock ->
                            RecordingCurrencyCatalog(network.makeCurrencyCatalog(repository, clock), refreshResults)
                        },
                    ),
                )
            },
            now = SeedFixtures.NOW,
            timeZone = SeedFixtures.TIME_ZONE,
        )
        process.seed(SeedProfile.MINIMAL_ORDERS)
        val currencies = CurrencyMetadataRepository(process.dependencies.environment.databaseHandle())
        val saved = runBlocking { currencies.replaceAll(listOf(CurrencyCode.TWD), updatedAt = SeedFixtures.NOW) }
        assertEquals<PersistenceResult<Unit>>(PersistenceResult.Success(Unit), saved)

        // When
        val screen = composeRule.launchMainActivity().also { screen = it }
        screen.openOrders()
        screen.waitForOrderCount(3)
        // 啟動後才檢查幣別清單，要等它做完
        screen.waitUntil { refreshResults.isNotEmpty() }

        // Then
        assertEquals<List<CurrencyRefreshResult>>(listOf(CurrencyRefreshResult.StillFresh), refreshResults)
        assertEquals(emptyList(), FirebaseApp.getApps(context))
    }

    /** 等到除錯用的 App Check 在背景讀完 FirebaseApp；還在讀就刪除 FirebaseApp 的話，行程會當掉 */
    private fun waitForDebugSecret() {
        val secrets = context.getSharedPreferences(DEBUG_SECRETS_NAME, Context.MODE_PRIVATE)
        composeRule.waitUntil(DEBUG_SECRET_TIMEOUT_MILLIS) { secrets.all.isNotEmpty() }
    }

    /**
     * 記下每次刷新結果的幣別清單
     *
     * @property base 正式的實作
     * @property results 依序加入刷新的結果
     */
    private class RecordingCurrencyCatalog(
        private val base: CurrencyCatalogProvider,
        private val results: MutableList<CurrencyRefreshResult>,
    ) : CurrencyCatalogProvider by base {

        /**
         * 由正式的實作刷新並記下結果
         *
         * @param maxAgeSeconds 快取超過幾秒視為過期
         * @return 正式實作的結果
         */
        override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult =
            base.refreshIfStale(maxAgeSeconds).also { results += it }
    }

    /** 測試使用的設定 */
    private companion object {

        /** 每一項都有內容，但不存在的後端與 Firebase 專案 */
        val unreachableBackend = BackendSettings(
            host = "backend.example.invalid",
            firebase = FirebaseSettings(
                projectId = "test",
                projectNumber = "1",
                appId = "1:1:android:1",
                apiKey = "test",
            ),
            collectsTelemetry = true,
        )

        /** App Check 保存 [unreachableBackend] 的除錯密鑰的檔案，名稱來自它的原始碼 */
        val DEBUG_SECRETS_NAME = "com.google.firebase.appcheck.debug.store." +
            FirebaseApp.getPersistenceKey(APP_CHECK_APP_NAME, unreachableBackend.firebase.toFirebaseOptions())

        /** 等待除錯密鑰的上限 */
        const val DEBUG_SECRET_TIMEOUT_MILLIS = 10_000L
    }
}
