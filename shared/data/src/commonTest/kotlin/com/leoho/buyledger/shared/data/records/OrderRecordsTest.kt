package com.leoho.buyledger.shared.data.records

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.data.MemoryLedger
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.failureOrFail
import com.leoho.buyledger.shared.data.makeFullOrder
import com.leoho.buyledger.shared.data.makeMemoryLedger
import com.leoho.buyledger.shared.data.makeOrder
import com.leoho.buyledger.shared.data.makeOrderRepository
import com.leoho.buyledger.shared.data.rowCount
import com.leoho.buyledger.shared.data.tableNames
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.domain.LedgerReadOrder
import com.leoho.buyledger.shared.parity.ParityOrder
import com.leoho.buyledger.shared.parity.orderMutationFixture
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.decodeFromJsonElement
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlin.time.Instant

/** [OrderRecords] 的寫入、讀取與刪除，在記憶體中的帳本上進行 */
class OrderRecordsTest {

    // spectra-scenario: shared-ledger-database / Writing and reading back an order
    /** 驗證每種清單都有多個項目的訂單寫入後，讀回的內容與各清單的順序都相同 */
    @Test
    fun insert_每種清單都有多個項目_讀回的內容與順序相同() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeFullOrder("A0001")

        // When
        ledger.save(order, makeFullOrder("A0002"))

        // Then
        assertEquals(order, ledger.fetchOrdersWithPhotos().first { it.id == "A0001" })
    }

    /** 驗證對照檔中輸入與預期結果的訂單，寫入後讀回的內容與寫入的相同 */
    @Test
    fun insert_對照檔的每筆訂單_讀回的內容相同() = runTest {
        // Given
        val orders = orderMutationFixture.cases
            .flatMap { case -> listOf(case.input["order"], case.input["secondaryOrder"], case.expected["order"]) }
            .filter { it != null && it != JsonNull }
            .map { Json.decodeFromJsonElement<ParityOrder>(requireNotNull(it)).toLedgerOrder() }
            // 對照檔的訂單編號會重複，改成各自不同的編號才能放進同一個資料庫
            .mapIndexed { index, order -> order.copy(id = "$index-${order.id}") }
        val ledger = makeMemoryLedger()

        // When
        ledger.save(*orders.toTypedArray())

        // Then
        assertTrue(orders.size > 100, "只有 ${orders.size} 筆")
        assertEquals(orders.associateBy { it.id }, ledger.fetchOrdersWithPhotos().associateBy { it.id })
    }

    /** 驗證備註與類別中的組合字、代理對與特殊字元寫入後逐字讀回 */
    @Test
    fun insert_組合字與特殊字元_讀回的內容逐字相同() = runTest {
        // Given：同一個字的兩種 Unicode 寫法、超出 UTF-16 基本平面的字、引號與控制字元
        val text = "\u304C\u304B\u3099\uD83D\uDC68\u200D\uD83D\uDC69 'a' \"b\" \\ \t\n;--"
        val order = makeOrder("A0001").copy(notes = text, categories = listOf("\u304C", "\u304B\u3099"))
        val ledger = makeMemoryLedger()

        // When
        ledger.save(order)

        // Then
        assertEquals(order, ledger.fetchOrders().single())
    }

    // spectra-scenario: shared-ledger-database / An order refers to a missing category
    /** 驗證類別不在主檔時，訂單照樣保存，讀回的類別與寫入的相同 */
    @Test
    fun insert_類別不在主檔_照樣保存() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeOrder("A0001").copy(categories = listOf("Item 9"))

        // When
        ledger.save(order)

        // Then
        assertEquals(listOf("Item 9"), ledger.fetchOrders().single().categories)
    }

    // spectra-scenario: shared-ledger-database / Removing an order
    /** 驗證刪除有多種清單的訂單時另一筆訂單不受影響，全部刪除後各資料表都沒有殘留的列 */
    @Test
    fun delete_有多種清單的訂單_子資料表沒有殘留() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val kept = makeFullOrder("A0002")
        ledger.save(makeFullOrder("A0001"), kept)

        // When
        ledger.handle.write { OrderRecords(it).delete("A0001") }.valueOrFail()

        // Then
        assertEquals(listOf(kept), ledger.fetchOrdersWithPhotos())
        ledger.handle.write { OrderRecords(it).delete("A0002") }.valueOrFail()
        assertEquals(
            emptyMap(),
            ledger.driver
                .tableNames()
                .associateWith(ledger.driver::rowCount)
                .filterValues { it > 0 },
        )
    }

    // spectra-scenario: shared-ledger-database / A stored amount that cannot be parsed
    /** 驗證金額讀不懂時，讀取失敗並回報資料表、訂單編號與欄位 */
    @Test
    fun fetchAll_金額不是數字_回傳帶訂單編號的資料毀損() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.save(makeOrder("A0001"), makeOrder("A0002"))
        ledger.execute("UPDATE LedgerOrder SET chargedAmount = 'abc' WHERE id = 'A0002'")

        // When
        val failure = ledger.handle.read { OrderRecords(it).fetchAll() }.failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DataCorruption("LedgerOrder", "A0002", "chargedAmount"), failure)
    }

    // spectra-scenario: shared-ledger-database / A stored status that matches no known case
    /** 驗證收款狀態不是已知的值時，讀取失敗並回報訂單編號與欄位，不改用預設值 */
    @Test
    fun fetchAll_收款狀態不是已知的值_回傳帶訂單編號的資料毀損() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.save(makeOrder("A0001"), makeOrder("A0002"))
        ledger.execute("UPDATE LedgerOrder SET paymentReceiptStatus = 'legacy-status' WHERE id = 'A0002'")

        // When
        val failure = makeOrderRepository(ledger.handle).fetchOrders().failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DataCorruption("LedgerOrder", "A0002", "paymentReceiptStatus"), failure)
    }

    /** 驗證清單的值或訂單狀態讀不懂時，讀取失敗並回報資料表、訂單編號與欄位 */
    @Test
    fun fetchAll_子資料表的值讀不懂_回傳帶訂單編號與欄位的資料毀損() = runTest {
        val updates = mapOf(
            "OrderItem SET quantity = 2147483648" to
                PersistenceFailure.DataCorruption("OrderItem", "A0001", "quantity"),
            "OrderItem SET unitPrice = ''" to PersistenceFailure.DataCorruption("OrderItem", "A0001", "unitPrice"),
            "OrderFeeEntry SET origin = 'x'" to PersistenceFailure.DataCorruption("OrderFeeEntry", "A0001", "origin"),
            "LedgerOrder SET status = 'x'" to PersistenceFailure.DataCorruption("LedgerOrder", "A0001", "status"),
        )
        for ((update, expected) in updates) {
            // Given
            val ledger = makeMemoryLedger()
            ledger.save(makeFullOrder("A0001"))
            ledger.execute("UPDATE $update")

            // When
            val failure = ledger.handle.read { OrderRecords(it).fetchAll() }.failureOrFail()

            // Then
            assertEquals(expected, failure)
        }
    }

    /** 驗證商品單價有 39 位有效數字時寫入失敗並回報 OrderItem 的 unitPrice，先寫入的訂單列也一併復原 */
    @Test
    fun insert_金額有39位有效數字_失敗且沒有寫入任何列() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val price = BigDecimal.parseString("1".repeat(39))
        val order = makeOrder("A0001").copy(items = listOf(LedgerOrderItem("item", "Item", 1, price)))

        // When
        val failure = ledger.handle.write { OrderRecords(it).insert(order) }.failureOrFail()

        // Then
        assertEquals(PersistenceFailure.UnstorableValue("OrderItem", "A0001", "unitPrice"), failure)
        assertEquals(0, ledger.driver.rowCount("LedgerOrder"))
    }

    /** 驗證金額有 38 位有效數字時，寫入後讀回的內容相同 */
    @Test
    fun insert_金額有38位有效數字_讀回的內容相同() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeOrder("A0001", chargedAmount = BigDecimal.parseString("-0." + "1".repeat(38)))

        // When
        ledger.save(order)

        // Then
        assertEquals(order, ledger.fetchOrders().single())
    }

    /** 驗證移除日期索引後，日期相同或編號只差大小寫的訂單，讀取順序仍與 [LedgerReadOrder] 相同 */
    @Test
    fun fetchAll_日期相同或編號只差大小寫_順序和LedgerReadOrder相同() = runTest {
        // Given
        val dates = listOf(2L, 1L, 2L, 3L).map(Instant::fromEpochMilliseconds)
        val ids = listOf("a1", "A10", "A2", "b", "B", "\uFF21", "\uD83D\uDE00", "")
        val orders = dates.flatMapIndexed { index, date -> ids.map { makeOrder("$it$index", date) } }
        val ledger = makeMemoryLedger()
        ledger.execute("DROP INDEX LedgerOrderByDate") // 順序要由查詢決定，不能靠索引剛好相同

        // When
        ledger.save(*orders.toTypedArray())

        // Then
        assertEquals(orders.sortedWith(LedgerReadOrder).map { it.id }, ledger.fetchOrders().map { it.id })
    }

    /**
     * 在 [MemoryLedger] 的同一次寫入中依序保存訂單，寫入失敗時測試失敗
     *
     * @param orders 要保存的訂單
     */
    private suspend fun MemoryLedger.save(vararg orders: LedgerOrder) {
        handle.write { database -> orders.forEach(OrderRecords(database)::insert) }.valueOrFail()
    }

    /**
     * 從 [MemoryLedger] 讀取全部訂單，讀取失敗時測試失敗
     *
     * @return 全部訂單，不含照片
     */
    private suspend fun MemoryLedger.fetchOrders(): List<LedgerOrder> =
        handle.read { OrderRecords(it).fetchAll() }.valueOrFail()

    /**
     * 從 [MemoryLedger] 讀取全部訂單，並以 [OrderRecords.fetchPhotos] 補上每筆的照片紀錄，讀取失敗時測試失敗
     *
     * @return 全部訂單，每筆帶有照片的雜湊與大小
     */
    private suspend fun MemoryLedger.fetchOrdersWithPhotos(): List<LedgerOrder> = handle
        .read { database ->
            val records = OrderRecords(database)
            records.fetchAll().map { it.copy(photos = records.fetchPhotos(it.id)) }
        }.valueOrFail()
}
