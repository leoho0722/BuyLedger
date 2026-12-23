package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.IdGenerator
import kotlin.test.Test
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

/** `coreModule` 正式實作的單元測試 */
class CoreModuleTest {

    /** 驗證識別碼是大寫的 UUID，和 Swift 端產生的格式相同，而且每次不同 */
    @Test
    fun newId_正式實作_產生不重複的大寫識別碼() {
        // Given
        val generator = makeIsolatedKoin(emptyList(), clockEpochMillis = null).get<IdGenerator>()

        // When
        val ids = List(2) { generator.newId() }

        // Then
        val format = Regex("[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}")
        assertTrue(ids.all(format::matches), "格式不符：$ids")
        assertNotEquals(ids.first(), ids.last())
    }
}
