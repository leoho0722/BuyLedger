@file:OptIn(ExperimentalCoroutinesApi::class, SharedTestingApi::class)

package com.leoho.buyledger.shared.bridge

import android.content.Context
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.AndroidDriverFactory
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancel
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.koin.core.context.stopKoin
import org.koin.core.error.InstanceCreationException
import org.koin.dsl.koinApplication
import java.io.File
import java.nio.file.Files
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.time.Clock

/** Android 入口函式的單元測試 */
class AndroidEntryPointsTest {

    /** 測試建立的暫存目錄 */
    private val temporaryDirectories = mutableListOf<File>()

    /** 清掉全域容器、主執行緒派送器與暫存目錄，讓每個測試從還沒啟動的狀態開始 */
    @AfterTest
    fun tearDown() {
        stopKoin()
        Dispatchers.resetMain()
        temporaryDirectories.forEach { it.deleteRecursively() }
    }

    /** 驗證第二次啟動回報已經建立，App 仍使用第一次的設定，綁定取得的 context 是 application context */
    @Test
    fun startSharedKoin_呼叫兩次_沿用第一次的設定與context() = runTest {
        // Given
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val context = HostContext()

        // When
        val results = listOf(
            startSharedKoin(context, makeConfiguration(clockEpochMillis = 1), makeHostBindings()),
            startSharedKoin(HostContext(), makeConfiguration(clockEpochMillis = 2), makeHostBindings()),
        )

        // Then
        val environment = appSharedEnvironment()
        assertEquals(listOf(SharedStartResult.STARTED, SharedStartResult.ALREADY_STARTED), results)
        assertEquals(
            1,
            environment.koin
                .get<Clock>()
                .now()
                .toEpochMilliseconds(),
        )
        assertSame<Context>(context, environment.koin.get<Context>())
        environment.close()
    }

    /** 驗證還沒啟動就取用 App 的環境時丟出錯誤，而不是建立另一個容器 */
    @Test
    fun appSharedEnvironment_還沒啟動_丟出錯誤() {
        // When / Then
        assertFailsWith<IllegalStateException> { appSharedEnvironment() }
    }

    /** 驗證兩個獨立環境各有自己的時鐘、偏好設定與資料庫目錄，只有第一個目錄已經有資料庫檔 */
    @Test
    fun makeSharedEnvironment_不同的資料庫目錄_互不影響() = runTest {
        // Given
        val dispatcher = StandardTestDispatcher(testScheduler)
        val configurations = listOf(1_000L, 2_000L).map(::makeTemporaryConfiguration)
        File(configurations.first().databaseDirectory, "BuyLedger-shared.db").writeText("不是資料庫")

        // When
        val (first, second) = configurations.map { makeHostEnvironment(dispatcher, it) }

        // Then
        assertEquals(
            1_000L,
            first.koin
                .get<Clock>()
                .now()
                .toEpochMilliseconds(),
        )
        assertEquals(
            2_000L,
            second.koin
                .get<Clock>()
                .now()
                .toEpochMilliseconds(),
        )
        assertNotSame(first.koin.get<PreferencesRepository>(), second.koin.get<PreferencesRepository>())
        assertNotSame(first.databaseHandle(), second.databaseHandle())
        assertSame(first.launchLedger(), first.launchLedger())
        assertNotSame(first.launchLedger(), second.launchLedger())
        // 這裡沒有系統的 SQLite，所以存在的檔案讀不出版本；兩個結果不同代表各自讀取自己的目錄
        assertIs<OpenDatabaseResult.Unreadable>(first.openDatabase())
        assertIs<OpenDatabaseResult.Missing>(second.openDatabase())
        first.close()
        second.close()
    }

    /** 驗證容器取得 Android 的資料庫連線與 App 交來的實作，建在平台能力之上的物件也能建立 */
    @Test
    fun makeSharedEnvironment_交來平台功能_容器取得同一個實作() = runTest {
        // Given
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val bindings = makeHostBindings()

        // When
        val environment = makeSharedEnvironment(HostContext(), makeConfiguration(), bindings)

        // Then
        val koin = environment.koin
        assertIs<AndroidDriverFactory>(koin.get<DriverFactory>())
        assertSame(bindings.nameCollator, koin.get<NameCollator>())
        assertSame(bindings.storeFaultReporter, koin.get<StoreFaultReporter>())
        assertNotNull(koin.getOrNull<PreferencesRepository>())
        environment.close()
    }

    /** 驗證主執行緒派送器會直接執行時，建立容器就失敗，而不是等到開第一個畫面 */
    @Test
    fun androidModules_主執行緒派送器會直接執行_建立容器時失敗() = runTest {
        // Given
        Dispatchers.setMain(UnconfinedTestDispatcher(testScheduler))
        val application = koinApplication(createEagerInstances = false) {
            modules(
                sharedModules(makeConfiguration()) +
                    androidModules(HostContext(), makeConfiguration(), makeHostBindings()),
            )
        }

        // When
        val failure = assertFailsWith<InstanceCreationException> { application.createEagerInstances() }

        // Then
        assertIs<IllegalArgumentException>(failure.cause)
        application.koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /**
     * 建立資料庫目錄已經存在的設定，測試結束時刪除目錄
     *
     * @param clockEpochMillis 固定的現在時間 (Unix 毫秒)
     * @return 使用新的暫存目錄的設定
     */
    private fun makeTemporaryConfiguration(clockEpochMillis: Long): SharedConfiguration {
        val directory = Files.createTempDirectory("android-environment").toFile()
        temporaryDirectories += directory
        return SharedConfiguration(
            databaseDirectory = directory.path,
            photosDirectory = File(directory, "OrderPhotos").path,
            clockEpochMillis = clockEpochMillis,
            allowsCustomAIModels = false,
        )
    }

    /**
     * 開啟這個環境設定的資料庫
     *
     * @return 開啟的結果
     */
    private suspend fun AndroidSharedEnvironment.openDatabase(): OpenDatabaseResult =
        databaseHandle().openExisting(koin.get<LedgerStorageLocation>())
}
