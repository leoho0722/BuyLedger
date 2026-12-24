package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CatalogWriteResult
import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerFailureKind
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerLookupKind
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.QuickCheckResult
import com.leoho.buyledger.shared.data.WriteBackPolicy
import com.leoho.buyledger.shared.migration.OpenLedgerResult
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotEquals
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.test.runTest
import org.koin.mp.KoinPlatform
import platform.Foundation.NSFileManager
import platform.Foundation.NSTemporaryDirectory
import platform.Foundation.NSUUID

/** Swift 入口函式的單元測試；全域容器在同一個行程只能建立一次，相關斷言都放在同一個測試 */
class SharedEntryPointsTest {

    // spectra-scenario: kmp-shared-module / Calling the entry function twice
    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    // spectra-scenario: primary-store-switch / A write before the write-back is attached
    /** 驗證第二次呼叫回傳失敗結果、全域容器仍可取用而且含有 iOS 的綁定，獨立環境不影響它，接上寫回掛勾前不能寫入 */
    @Test
    fun initKoin_呼叫兩次_第二次回傳已建立而且容器仍可使用() = runTest {
        // Given
        val fixedMillis = 1_700_000_000_000L

        // When
        val results = listOf(initKoin(makeConfiguration()), initKoin(makeConfiguration(clockEpochMillis = 1)))
        val environment = makeSharedEnvironment(
            makeConfiguration(clockEpochMillis = fixedMillis),
            requiresWriteBack = false,
        )

        // Then
        assertEquals(listOf(SharedStartResult.STARTED, SharedStartResult.ALREADY_STARTED), results)
        assertEquals(fixedMillis, environment.clock().now().toEpochMilliseconds())
        val appTime = appSharedEnvironment().clock().now().toEpochMilliseconds()
        assertFalse(appTime in setOf(1, fixedMillis), "App 的時鐘被其他設定改變：$appTime")
        assertIs<LocalizedStandardNameCollator>(KoinPlatform.getKoin().get<NameCollator>())
        val write = appSharedEnvironment().lookupLedger()
            .addItem(LedgerLookupKind.CATEGORY, "服飾", isCardless = false, isBankTransfer = false)
        // 資料庫沒有開啟；因為還沒接上掛勾而先被擋下時才是 SAVE_FAILED
        assertEquals(LedgerFailureKind.SAVE_FAILED, assertIs<CatalogWriteResult.Failed>(write).failure.kind)
        // App 用到的物件都在全域容器取得到；只取得物件，不會建立資料庫
        appSharedEnvironment().run {
            migrationLedger()
            ledgerReset()
            makeLegacyImportSession()
            ledgerWriter()
            orderLedger()
            campaignLedger()
            lookupLedger()
            currencyLedger()
            ledgerInspector()
            shadowJournal()
            landingJournal()
            sharedPrimaryJournal()
            formulaReconciliation()
            close()
        }
    }

    // spectra-scenario: kmp-shared-module / A shared function needs the current time
    /** 驗證兩個獨立環境各自回傳自己的時間 */
    @Test
    fun makeSharedEnvironment_不同的固定時間_各自回傳自己的時間() {
        // Given
        val environments = listOf(1_000L, 2_000L).map {
            makeSharedEnvironment(makeConfiguration(clockEpochMillis = it), requiresWriteBack = false)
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
        val configuration = SharedConfiguration(directory, "$directory/photos", clockEpochMillis = null)
        val koin = makeIsolatedKoin(configuration, listOf(iosPlatformModule(WriteBackPolicy.NOT_USED)))
        val handle = koin.get<DatabaseHandle>()
        assertEquals(CreateDatabaseResult.Created, handle.create(koin.get<LedgerStorageLocation>()))
        assertEquals(QuickCheckResult.PASSED, handle.quickCheck())

        // When
        SharedEnvironment(koin).close()

        // Then
        assertEquals(QuickCheckResult.DATABASE_UNAVAILABLE, handle.quickCheck())
        assertNotEquals(emptyList<Any?>(), NSFileManager.defaultManager.contentsOfDirectoryAtPath(directory, null))
        NSFileManager.defaultManager.removeItemAtPath(directory, null)
    }

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /** 驗證遷移用的物件都取得到，狀態與移開各只有一個，每次匯入都是新的 */
    @Test
    fun migrationLedger_獨立環境_取得遷移用的物件() = runTest {
        // Given
        val environment = makeSharedEnvironment(makeConfiguration(), requiresWriteBack = false)

        // When
        val sessions = List(2) { environment.makeLegacyImportSession() }

        // Then
        assertEquals(OpenLedgerResult.Missing, environment.migrationLedger().open())
        assertSame(environment.migrationLedger(), environment.migrationLedger())
        assertSame(environment.ledgerReset(), environment.ledgerReset())
        assertSame(environment.ledgerWriter(), environment.ledgerWriter())
        assertNotSame(sessions.first(), sessions.last())
    }
}
