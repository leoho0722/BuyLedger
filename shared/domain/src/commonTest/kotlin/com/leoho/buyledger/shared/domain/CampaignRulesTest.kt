package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 開團的已結團判斷、顯示順序與重名檢查的單元測試 */
class CampaignRulesTest {

    /** 驗證有結團日期才算已結團，收單狀態不影響 */
    @Test
    fun isSettled_有沒有結團日期_只看結團日期() {
        // Given
        val campaigns = listOf(
            campaign("1", status = CampaignStatus.CLOSED),
            campaign("2", settledDate = Instant.parse("2026-12-01T00:00:00Z")),
        )

        // When
        val settled = campaigns.map { it.isSettled }

        // Then
        assertEquals(listOf(false, true), settled)
    }

    /** 驗證開團依開團日期由新到舊排列，日期相同時依編號的 code point */
    @Test
    fun compare_日期不同與相同_由新到舊再依編號() {
        // Given：U+10000 的 UTF-16 碼元排在 U+FF21 之前，碼位排在它之後
        val campaigns = listOf(
            campaign("\uD800\uDC00", openDate = "2026-11-01T00:00:00Z"),
            campaign("B", openDate = "2026-10-01T00:00:00Z"),
            campaign("\uFF21", openDate = "2026-11-01T00:00:00Z"),
            campaign("C", openDate = "2026-12-01T00:00:00Z"),
        )

        // When
        val identifiers = campaigns.sortedWith(CampaignReadOrder).map { it.id }

        // Then
        assertEquals(listOf("C", "\uFF21", "\uD800\uDC00", "B"), identifiers)
    }

    /** 驗證新增的名稱去掉頭尾空白後和既有開團正規等價時是重名，大小寫不同不算 */
    @Test
    fun hasNameConflict_新增同名_前後空白與正規等價都是重名() {
        // Given
        val campaigns = listOf(campaign("1", name = "Spring"), campaign("2", name = " $COMPOSED_NAME "))
        val names = listOf("Spring", "  Spring\n", DECOMPOSED_NAME, "Summer", "spring")

        // When
        val conflicts = names.map { campaigns.hasNameConflict(it, original = null) }

        // Then
        assertEquals(listOf(true, true, true, false, false), conflicts)
    }

    /** 驗證編輯時改成另一個開團的名稱是重名，改成沒有人使用的名稱則放行 */
    @Test
    fun hasNameConflict_改成同名與改成新名稱_只有同名是重名() {
        // Given
        val original = campaign("1", name = "Spring")
        val campaigns = listOf(original, campaign("2", name = "Summer"))
        val names = listOf("Summer", " Summer ", "Autumn")

        // When
        val conflicts = names.map { campaigns.hasNameConflict(it, original) }

        // Then
        assertEquals(listOf(true, true, false), conflicts)
    }

    /** 驗證清單裡同一個開團已經改成輸入的名稱時，不把自己當成重名 */
    @Test
    fun hasNameConflict_同一個開團已改成輸入的名稱_不是重名() {
        // Given
        val original = campaign("1", name = "Spring")
        val campaigns = listOf(campaign("1", name = "Summer"))

        // When
        val isConflict = campaigns.hasNameConflict("Summer", original)

        // Then
        assertEquals(false, isConflict)
    }

    /** 驗證名稱沒有改變時放行，即使清單裡另一個開團已經同名 */
    @Test
    fun hasNameConflict_名稱沒變而舊資料已經同名_不是重名() {
        // Given
        val original = campaign("1", name = COMPOSED_NAME)
        val campaigns = listOf(original, campaign("2", name = COMPOSED_NAME))
        val names = listOf(COMPOSED_NAME, DECOMPOSED_NAME, "  $COMPOSED_NAME  ")

        // When
        val conflicts = names.map { campaigns.hasNameConflict(it, original) }

        // Then
        assertEquals(List(3) { false }, conflicts)
    }

    /**
     * 測試用的開團，只指定和測試有關的欄位
     *
     * @param id 開團編號
     * @param name 開團名稱
     * @param openDate ISO-8601 格式的開團日期
     * @param status 收單狀態
     * @param settledDate 結團日期
     * @return 沒有結單日與備註的 [Campaign]
     */
    private fun campaign(
        id: String,
        name: String = "campaign",
        openDate: String = "2026-12-01T00:00:00Z",
        status: CampaignStatus = CampaignStatus.ONGOING,
        settledDate: Instant? = null,
    ) = Campaign(
        id = id,
        name = name,
        openDate = Instant.parse(openDate),
        closeDate = null,
        status = status,
        settledDate = settledDate,
        notes = "",
    )
}
