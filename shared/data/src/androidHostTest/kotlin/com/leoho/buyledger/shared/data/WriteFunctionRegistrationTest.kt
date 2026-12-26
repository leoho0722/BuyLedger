package com.leoho.buyledger.shared.data

import java.lang.reflect.Modifier
import kotlin.test.Test
import kotlin.test.assertEquals

/** 只有 JVM 能列出類別的函式，所以在 Android host 執行 */
class WriteFunctionRegistrationTest {

    // spectra-scenario: primary-store-switch / A new write operation without a write-back
    /** 驗證三個 repository 的非私有函式扣掉讀取函式之後，和 [WriteFunctionTable] 的函式相同；只供模組內使用的多載和公開的同名函式算同一個 */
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
            val (internalNames, publicNames) = repository.declaredMethods
                .filter { Modifier.isPublic(it.modifiers) && !it.isSynthetic }
                .map { it.name }
                .filterNot { it.startsWith("fetch") || it == "countOrders" }
                .partition { '$' in it }
                .let { (internal, public) -> internal.map(::declaredName) to public.map(::declaredName) }

            // Then：公開的同名多載各要登記一次，所以比對清單而不是集合
            assertEquals(names.sorted(), publicNames.sorted(), repository.simpleName)
            assertEquals(emptySet(), internalNames.toSet() - names.toSet(), repository.simpleName)
        }
    }

    /**
     * 把 JVM 的函式名稱還原成原始碼的名稱
     *
     * @param name JVM 的函式名稱
     * @return 去掉模組名稱與雜湊的名稱
     */
    private fun declaredName(name: String): String = name.substringBefore('$').substringBefore('-')
}
