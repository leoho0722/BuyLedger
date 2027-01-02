@file:OptIn(SharedTestingApi::class)

package com.leoho.buyledger

import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.shared.bridge.SharedTestingApi
import com.leoho.buyledger.shared.bridge.appSharedEnvironment
import com.leoho.buyledger.shared.data.IntegrityCheckResult
import com.leoho.buyledger.testing.TestBuyLedgerApplication
import kotlinx.coroutines.runBlocking
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試 App 的行程啟動時做的事；測試行程本身就是由 [BuyLedgerApplication] 啟動 */
class BuyLedgerApplicationTest {

    // spectra-scenario: android-app / The process starts without an activity
    /** 驗證行程啟動後共用物件可以取用，但沒有 App 層級的 Store，資料庫也沒有開啟 */
    @Test
    fun onCreate_沒有畫面_容器建立而且資料庫沒有開啟() = runBlocking<Unit> {
        // Given
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val application = context.applicationContext as TestBuyLedgerApplication

        // When
        val result = appSharedEnvironment().databaseHandle().checkIntegrity()

        // Then
        assertEquals(IntegrityCheckResult.DATABASE_UNAVAILABLE, result)
        assertFalse(application.productionDependencies.isSessionCreated, "沒有畫面就建立了 App 層級的 Store")
    }
}
