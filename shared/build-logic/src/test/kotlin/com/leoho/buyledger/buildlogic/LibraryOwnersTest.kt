package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 第三方函式庫歸屬表的單元測試 */
class LibraryOwnersTest {

    /** 驗證負責的模組可以依賴歸屬表的函式庫，其他函式庫不受限制 */
    @Test
    fun violations_負責的模組與不在表內的函式庫_沒有違規() {
        // Given
        val dependencies = mapOf(
            ":bridge" to setOf("io.insert-koin:koin-core"),
            ":data" to setOf(
                "androidx.sqlite:sqlite-framework",
                "app.cash.sqldelight:native-driver",
                "org.jetbrains.kotlinx:kotlinx-io-core",
            ),
            ":domain" to setOf("org.jetbrains.kotlinx:kotlinx-datetime"),
            ":network" to setOf("com.google.crypto.tink:tink-android"),
        )

        // When / Then
        assertEquals(emptyList(), LibraryOwners.violations(dependencies))
    }

    /** 驗證其他模組依賴 Koin、SQLDelight、它的驅動或 Tink 時，指出模組、函式庫與負責的模組 */
    @Test
    fun violations_其他模組依賴歸屬表的函式庫_列出違規的依賴() {
        // Given
        val dependencies = mapOf(
            ":presentation" to setOf("io.insert-koin:koin-core"),
            ":capabilities" to setOf("com.google.crypto.tink:tink-android"),
            ":bridge" to setOf(
                "androidx.sqlite:sqlite-framework",
                "app.cash.sqldelight:runtime",
                "co.touchlab:sqliter-driver",
            ),
        )

        // When
        val violations = LibraryOwners.violations(dependencies)

        // Then
        val expected = listOf(
            ":bridge 不可依賴 androidx.sqlite:sqlite-framework，只有 :data 可以",
            ":bridge 不可依賴 app.cash.sqldelight:runtime，只有 :data 可以",
            ":bridge 不可依賴 co.touchlab:sqliter-driver，只有 :data 可以",
            ":capabilities 不可依賴 com.google.crypto.tink:tink-android，只有 :network 可以",
            ":presentation 不可依賴 io.insert-koin:koin-core，只有 :bridge 可以",
        )
        assertEquals(expected, violations)
    }
}
