package com.leoho.buyledger.shared.data.checksum

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.makeCampaign
import com.leoho.buyledger.shared.data.makeFeeItem
import com.leoho.buyledger.shared.data.makeFullOrder
import com.leoho.buyledger.shared.data.makeMemoryLedger
import com.leoho.buyledger.shared.data.tableNames
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

/** 資料表新增了欄位卻沒有寫進資料集時，兩個資料庫的 checksum 會在內容不同時仍然相同 */
class DatasetSerializationKeysTest {

    /** 每張資料表的欄位在資料集的來源；一對多的資料表是清單的一個元素 */
    private val serializedColumns: Map<String, Set<String>> = run {
        val lines = makeFullDataset().lines().associateBy { it.entity }
        val order = lines.getValue(DatasetEntity.ORDER).fields
        val orderSource = lines.getValue(DatasetEntity.ORDER_SOURCE).fields
        val acceptedPaymentMethod = orderSource.element("acceptedPaymentMethods")
        mapOf(
            "Category" to lines.getValue(DatasetEntity.CATEGORY).fields.valueNames(),
            "PaymentMethod" to lines.getValue(DatasetEntity.PAYMENT_METHOD).fields.valueNames(),
            "OrderSource" to orderSource.valueNames(),
            "OrderSourceFee" to orderSource.element("fees").valueNames(),
            "OrderSourceAcceptedPaymentMethod" to acceptedPaymentMethod.valueNames(),
            "OrderSourceAcceptedPaymentMethodFee" to acceptedPaymentMethod.element("fees").valueNames(),
            "ReconciliationStatus" to lines.getValue(DatasetEntity.RECONCILIATION_STATUS).fields.valueNames(),
            "FeeItem" to lines.getValue(DatasetEntity.FEE_ITEM).fields.valueNames(),
            "Campaign" to lines.getValue(DatasetEntity.CAMPAIGN).fields.valueNames(),
            "CampaignReminder" to lines.getValue(DatasetEntity.CAMPAIGN_REMINDER_LINK).fields.valueNames(),
            "LedgerOrder" to order.valueNames(),
            "OrderItem" to order.element("items").valueNames(),
            "OrderFeeEntry" to order.element("feeEntries").valueNames(),
            // 清單的元素只有一個值，沒有名稱
            "OrderCategory" to order.singleValue("categories", column = "categoryName"),
            "OrderCampaign" to order.singleValue("campaignNames", column = "campaignName"),
            "OrderMergedSource" to order.singleValue("mergedSourceIds", column = "sourceOrderId"),
            "OrderPhoto" to order.singleValue("photos", column = "sha256"),
        )
    }

    /** 不寫進資料集的資料表與理由 */
    private val excludedTables = mapOf(
        "CurrencyMetadata" to "可以重新下載的快取",
        "MigrationMeta" to "遷移的狀態，不是帳本資料",
        "MigrationIssue" to "遷移的狀態，不是帳本資料",
    )

    /** 不寫進資料集的欄位與理由 */
    private val excludedColumns = mapOf(
        "OrderItem.id" to "SwiftData 沒有保存，每次讀出都不同",
        "OrderPhoto.byteCount" to "由照片的內容決定，雜湊相同時大小就相同",
    ) + childTables.flatMap { (table, columns) -> columns.map { "$table.$it" to "表達屬於哪一筆與順序，寫成巢狀的清單" } }

    // spectra-scenario: ledger-dataset-checksum / An attribute is added to the order record
    @Test
    fun lines_每張資料表的欄位_都寫進資料集或列在排除清單() = runTest {
        // Given
        val driver = makeMemoryLedger().driver

        // When
        val storedColumns = driver.tableNames().filterNot(excludedTables::containsKey)
            .associateWith { table -> driver.columnNames(table).filterNot { "$table.$it" in excludedColumns }.toSet() }

        // Then
        assertEquals(storedColumns, serializedColumns)
    }

    @Test
    fun lines_訂單與訂單來源的清單_都有對應的資料表() {
        // When
        val lines = makeFullDataset().lines().associateBy { it.entity }

        // Then
        assertEquals(
            setOf("items", "categories", "campaignNames", "photos", "mergedSourceIds", "feeEntries"),
            lines.getValue(DatasetEntity.ORDER).fields.listNames(),
        )
        assertEquals(
            setOf("fees", "acceptedPaymentMethods"),
            lines.getValue(DatasetEntity.ORDER_SOURCE).fields.listNames(),
        )
    }

    private fun makeFullDataset() = LedgerDataset(
        categories = listOf("Tea"),
        paymentMethods = listOf(PaymentMethodInfo("Cash", PaymentMethodFlags(isCardless = false, isBankTransfer = false))),
        orderSources = listOf(
            OrderSourceInfo(
                name = "Shop",
                fees = listOf(FeeItemValue("Fee", BigDecimal.ONE)),
                acceptedPaymentMethods = listOf(
                    AcceptedPaymentMethod("Cash", listOf(FeeItemValue("Fee", BigDecimal.ONE))),
                ),
            ),
        ),
        reconciliationStatuses = listOf("Done"),
        feeItems = listOf(makeFeeItem("Fee")),
        campaigns = listOf(makeCampaign("C1")),
        reminderLinks = listOf(CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(0))),
        orders = listOf(makeFullOrder("A1")),
    )

    /** 不是清單的欄位 */
    private fun DatasetFields.valueNames(): Set<String> = fields.filter { it.second !is List<*> }.map { it.first }.toSet()

    private fun DatasetFields.listNames(): Set<String> = fields.filter { it.second is List<*> }.map { it.first }.toSet()

    private fun DatasetFields.list(name: String): List<*> = fields.first { it.first == name }.second as List<*>

    private fun DatasetFields.element(listName: String): DatasetFields = list(listName).first() as DatasetFields

    private fun DatasetFields.singleValue(listName: String, column: String): Set<String> {
        check(list(listName).first() is String) { "$listName 的元素不是一個值" }
        return setOf(column)
    }

    private fun SqlDriver.columnNames(table: String): List<String> = executeQuery(
        identifier = null,
        sql = "SELECT name FROM pragma_table_info('$table')",
        mapper = { cursor ->
            val names = mutableListOf<String>()
            while (cursor.next().value) names += requireNotNull(cursor.getString(0))
            QueryResult.Value(names)
        },
        parameters = 0,
    ).value

    private companion object {

        /** 一對多的資料表用來指向上一層與保存順序的欄位 */
        val childTables = mapOf(
            "OrderSourceFee" to listOf("orderSourceName", "position"),
            "OrderSourceAcceptedPaymentMethod" to listOf("orderSourceName", "position"),
            "OrderSourceAcceptedPaymentMethodFee" to listOf("orderSourceName", "paymentMethodPosition", "position"),
            "OrderItem" to listOf("orderId", "position"),
            "OrderFeeEntry" to listOf("orderId", "position"),
            "OrderCategory" to listOf("orderId", "position"),
            "OrderCampaign" to listOf("orderId", "position"),
            "OrderMergedSource" to listOf("orderId", "position"),
            "OrderPhoto" to listOf("orderId", "position"),
        )
    }
}
