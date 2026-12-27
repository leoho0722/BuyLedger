package com.leoho.buyledger.testing

import com.leoho.buyledger.shared.debugsupport.SeedProfile
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.coroutines.runBlocking

/** 測試種子資料寫得進正式的資料庫，而且 [SeedFixtures] 的編號和 `shared/debug-support` 相同 */
class SeedFixturesTest {

    /** 目前的安裝 */
    private var openedInstallation: TestInstallation? = null

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedInstallation?.delete()
    }

    /** 驗證每一組種子寫入之後都通過啟動準備，而且找得到常數列出的訂單 */
    @Test
    fun seed_每一組有訂單的種子_找得到常數列出的訂單() {
        // Given
        val orderIdsByProfile = mapOf(
            SeedProfile.MINIMAL_ORDERS to listOf(
                SeedFixtures.Orders.MINIMAL_TODAY,
                SeedFixtures.Orders.MINIMAL_YESTERDAY,
                SeedFixtures.Orders.MINIMAL_LAST_WEEK,
            ),
            SeedProfile.FULL_ORDERS to listOf(
                SeedFixtures.Orders.FULL_LATEST,
                SeedFixtures.Orders.FULL_SAME_CUSTOMER,
                SeedFixtures.Orders.FULL_MERGED,
            ),
            SeedProfile.PAYMENT_METHOD_CORRECTION to listOf(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION),
            SeedProfile.MERGE_CANDIDATES to
                listOf(SeedFixtures.Orders.MERGE_PRIMARY) + SeedFixtures.Orders.MERGE_CANDIDATES,
            SeedProfile.PHOTOS to listOf(SeedFixtures.Orders.WITH_PHOTOS),
            SeedProfile.REVENUE_ATTRIBUTION to
                SeedFixtures.Orders.REVENUE_SOURCES + SeedFixtures.Orders.REVENUE_RESULT,
            SeedProfile.CATEGORY_FILTER to SeedFixtures.Orders.CATEGORY_FILTER_ALL,
            SeedProfile.CATEGORY_FILTER_LARGE to SeedFixtures.Orders.CATEGORY_FILTER_LARGE_MATCHES,
        )

        orderIdsByProfile.forEach { (profile, orderIds) ->
            // When
            val installation = TestInstallation("SeedFixturesTest").also { openedInstallation = it }
            val process = start(installation)
            process.seed(profile)
            process.openLedger()

            // Then
            val missing = runBlocking { orderIds.filterNot { process.hasOrder(it) } }
            assertEquals(emptyList(), missing, "$profile")
            installation.delete()
        }
    }

    /** 驗證重新啟動後再寫入種子時，不會蓋掉測試新增的訂單 */
    @Test
    fun seed_重新啟動後再寫入_保留測試的修改() {
        // Given
        val installation = TestInstallation("SeedFixturesTest").also { openedInstallation = it }
        val process = start(installation)
        process.seed(SeedProfile.MINIMAL_ORDERS)
        process.openLedger()
        runBlocking { process.addOrder("ADDED-1", "王小明") }
        installation.stop()

        // When
        val restarted = start(installation)
        restarted.seed(SeedProfile.MINIMAL_ORDERS)
        restarted.openLedger()

        // Then
        assertTrue(runBlocking { restarted.hasOrder("ADDED-1") })
        assertTrue(runBlocking { restarted.hasOrder(SeedFixtures.Orders.MINIMAL_TODAY) })
    }

    /**
     * 以種子的時間與時區開始行程
     *
     * @param installation 要開始的安裝
     * @return 還沒開啟帳本的行程
     */
    private fun start(installation: TestInstallation): TestProcess =
        installation.start(
            overrides = { withFakePlatform() },
            now = SeedFixtures.NOW,
            timeZone = SeedFixtures.TIME_ZONE,
        )
}
