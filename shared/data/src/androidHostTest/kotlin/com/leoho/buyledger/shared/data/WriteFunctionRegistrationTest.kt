package com.leoho.buyledger.shared.data

import java.lang.reflect.Modifier
import kotlin.test.Test
import kotlin.test.assertEquals

/** 只有 JVM 能列出類別的函式，所以在 Android host 執行 */
class WriteFunctionRegistrationTest {

    // spectra-scenario: primary-store-switch / A new write operation without a write-back
    /** 驗證三個 repository 的非私有函式扣掉讀取函式之後，和 [WriteFunctionTable] 的函式相同，多載只算一次 */
    @Test
    fun writeFunctions_每個非私有的寫入函式_都登記了寫回操作() {
        // Given
        val table = WriteFunctionTable(LedgerStorageLocation("ledger", "photos"))
        val registeredNames = mapOf(
            OrderRepository::class.java to table.orders.map { it.name },
            CampaignRepository::class.java to table.campaigns.map { it.name },
            LookupRepository::class.java to table.lookups.map { it.name },
        )

        for ((repository, names) in registeredNames) {
            // When：`internal` 函式在 JVM 也是公開的，`$` 之後是模組名稱；帶 value class 參數的函式會在 `-` 之後加上雜湊
            val functionNames = repository.declaredMethods
                .filter { Modifier.isPublic(it.modifiers) && !it.isSynthetic }
                .map { it.name.substringBefore('$').substringBefore('-') }
                .filterNot { it.startsWith("fetch") || it == "countOrders" }

            // Then
            assertEquals(names.toSortedSet(), functionNames.toSortedSet(), repository.simpleName)
        }
    }
}
