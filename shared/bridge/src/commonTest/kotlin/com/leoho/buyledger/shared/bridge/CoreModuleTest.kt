package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.IdGenerator
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlin.time.Instant

/** `coreModule` 正式實作的單元測試 */
class CoreModuleTest {

    /** 驗證識別碼是大寫的 UUID，和 Swift 端產生的格式相同，而且每次不同 */
    @Test
    fun newId_正式實作_產生不重複的大寫識別碼() {
        // Given
        val generator = makeIsolatedKoin(makeConfiguration(), platformModules = emptyList()).get<IdGenerator>()

        // When
        val ids = List(2) { generator.newId() }

        // Then
        val format = Regex("[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}")
        assertTrue(ids.all(format::matches), "格式不符：$ids")
        assertNotEquals(ids.first(), ids.last())
    }

    /** 驗證現在的時間沒有毫秒以下的部分；資料庫只存到毫秒，多出來的部分會讓寫入前後的時間不相等 */
    @Test
    fun now_正式實作_沒有毫秒以下的部分() {
        // Given
        val clock = makeIsolatedKoin(makeConfiguration(), platformModules = emptyList()).get<Clock>()

        // When
        val times = List(20) { clock.now() }

        // Then
        assertEquals(times.map { Instant.fromEpochMilliseconds(it.toEpochMilliseconds()) }, times)
    }
}
