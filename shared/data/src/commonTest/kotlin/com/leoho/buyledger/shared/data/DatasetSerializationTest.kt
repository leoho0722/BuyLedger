package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration.Companion.microseconds
import kotlin.time.Instant

/** 資料集每一行的順序與時間的寫法，其他寫法由 `repository-scenarios` 的案例驗證 */
class DatasetSerializationTest {

    /** 驗證每種紀錄的輸入順序都相反時，產生的行相同，且類別依名稱的位元組順序排列 */
    @Test
    fun lines_每種紀錄的順序都相反_結果相同() {
        // Given
        val names = listOf("a", "B", "\uFF5E", "\uD83C\uDF75")
        val links = names.flatMap { id ->
            listOf(1L, 2L).map { CampaignReminderLink("C", id, Instant.fromEpochMilliseconds(it)) }
        }
        fun dataset(names: List<String>, links: List<CampaignReminderLink>) = LedgerDataset(
            categories = names,
            paymentMethods = names.map { PaymentMethodInfo(it, PaymentMethodFlags(false, false)) },
            orderSources = names.map { OrderSourceInfo(it, emptyList(), emptyList()) },
            reconciliationStatuses = names,
            feeItems = names.map(::makeFeeItem),
            campaigns = names.map { makeCampaign(it) },
            reminderLinks = links,
            orders = names.map { makeOrder(it) },
        )

        // When
        val lines = dataset(names, links).lines()
        val linesInReverse = dataset(names.reversed(), links.reversed()).lines()

        // Then
        assertEquals(lines.map { it.text }, linesInReverse.map { it.text })
        assertEquals(names.sortedBy { it.encodeToByteArray().toHexString() }, lines.take(4).map { it.key })
    }

    /** 驗證日期不滿一毫秒的部分向下捨去，早於紀元的時間也一樣 */
    @Test
    fun lines_時間有不滿一毫秒的部分_向下捨去() {
        // Given
        val beforeEpoch = Instant.fromEpochMilliseconds(-1) + 1.microseconds
        val dataset = LedgerDataset(
            categories = emptyList(),
            paymentMethods = emptyList(),
            orderSources = emptyList(),
            reconciliationStatuses = emptyList(),
            feeItems = emptyList(),
            campaigns = emptyList(),
            reminderLinks = emptyList(),
            orders = listOf(makeOrder("A1", date = beforeEpoch)),
        )

        // When
        val line = dataset.lines().single().text

        // Then
        assertEquals("-1", Regex("\"date\":([^,]+)").find(line)?.groupValues?.get(1))
    }
}
