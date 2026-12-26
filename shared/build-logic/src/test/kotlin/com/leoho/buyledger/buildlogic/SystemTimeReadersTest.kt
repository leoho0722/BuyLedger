package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 檢查 `:core-model` 與 `:domain` 不讀取系統時間的單元測試 */
class SystemTimeReadersTest {

    /** 兩個模組各一個沒有違規的正式原始碼 */
    private val cleanSources = mapOf(
        "core-model/src/commonMain/kotlin/Calendar.kt" to "class LedgerCalendar(val timeZone: TimeZone)",
        "domain/src/commonMain/kotlin/Stats.kt" to "fun stats(now: Instant, calendar: LedgerCalendar) = now",
    )

    /** 驗證註解、字串、測試與其他模組提到系統時間都沒有違規 */
    @Test
    fun violations_註解字串測試與其他模組_沒有違規() {
        // Given
        val sources = cleanSources + mapOf(
            "domain/src/commonMain/kotlin/Notes.kt" to
                "/** 不使用 Clock.System */\nval text = \"currentTimeZone\" // currentSystemDefault",
            "domain/src/commonTest/kotlin/StatsTest.kt" to "val now = Clock.System.now()",
            "bridge/src/commonMain/kotlin/CoreModule.kt" to "val clock = WholeMillisecondClock(Clock.System)",
        )

        // When
        val violations = SystemTimeReaders.violations(sources)

        // Then
        assertEquals(emptyList(), violations)
    }

    // spectra-scenario: kmp-shared-module / Searching for system time zone access
    /** 驗證兩個模組讀取系統的時鐘與時區時，逐一指出檔案與行 */
    @Test
    fun violations_讀取系統時鐘與時區_指出檔案與行() {
        // Given
        val calendar = "core-model/src/commonMain/kotlin/Zones.kt"
        val stats = "domain/src/commonMain/kotlin/Now.kt"
        val sources = cleanSources + mapOf(
            calendar to
                "val zone = TimeZoneContext.System.currentTimeZone()\nval old = TimeZone.currentSystemDefault()",
            stats to "import kotlin.time.Clock\n\nval now = Clock.System.now()",
        )

        // When
        val violations = SystemTimeReaders.violations(sources)

        // Then
        assertEquals(listOf(message("$calendar:1"), message("$calendar:2"), message("$stats:3")), violations)
    }

    /** 驗證其中一個模組沒有正式原始碼時回報，不當成通過 */
    @Test
    fun violations_沒有正式原始碼_回報() {
        // Given
        val sources = cleanSources.filterKeys { it.startsWith("domain/") }

        // When
        val violations = SystemTimeReaders.violations(sources)

        // Then
        assertEquals(listOf("沒有找到 :core-model 的正式原始碼，無法檢查它有沒有讀取系統時間"), violations)
    }

    /**
     * 一則讀取系統時間的違規說明
     *
     * @param location 檔案與行號
     * @return 預期的說明
     */
    private fun message(location: String): String =
        "$location 不可讀取系統的時鐘或時區，改以參數接收 Instant 與 LedgerCalendar"
}
