package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** 測試由表單輸入整理成要保存的訂單 */
class OrderEditSaveRulesTest {

    /** 驗證編輯時空白的客戶名稱、訂單來源、類別與付款方式沿用原訂單的值 */
    @Test
    fun orderToSave_既有訂單欄位為空_沿用原值() {
        // Given
        val base = formOrder()
        val session = existing(base) {
            it.copy(customerName = "  ", orderSource = "", categories = listOf("", " "), paymentMethod = "")
        }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(base.customer, order.customer)
        assertEquals("蝦皮", order.orderSource)
        assertEquals(listOf("食品"), order.categories)
        assertEquals("信用卡", order.paymentMethod)
        assertEquals("BL-001", order.id)
    }

    /** 驗證既有訂單每個欄位的修改都寫入，只有客戶縮寫與分級維持原訂單的值 */
    @Test
    fun orderToSave_既有訂單改了每個欄位_全部寫入() {
        // Given
        val base = formOrder(categories = listOf("食品"), notes = "舊備註")
        val expected = base.copy(
            customer = base.customer.copy(name = "陳美惠"),
            status = OrderStatus.PURCHASED,
            currency = CurrencyCode("JPY"),
            date = taipeiTime("2026-04-01T08:15:00"),
            items = listOf(
                LedgerOrderItem("ITEM-2", "果凍", 3, amount("45.5")),
                LedgerOrderItem("ITEM-1", "零食箱", 1, amount("160")),
            ),
            itemCost = amount("310"),
            domesticShipping = amount("61"),
            internationalShipping = amount("82"),
            foreignDomesticShipping = amount("23"),
            chargedAmount = amount("1500"),
            cardlessDeductionAmount = amount("200"),
            cardlessSupplementAmount = amount("50"),
            orderSource = "官網",
            categories = listOf("玩具"),
            paymentMethod = "無卡分期",
            notes = "新備註",
            reconciliationStatus = "待對帳",
            campaignNames = listOf("春季團"),
            paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
            feeEntries = listOf(formFee("包材費", "30")),
        )
        val session = existing(base) { expected.toEditInput(emptyList()) }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(expected, order)
    }

    /** 驗證新訂單的商品依順序寫入識別值、名稱、數量與單價 */
    @Test
    fun orderToSave_新訂單有兩項商品_依序寫入() {
        // Given
        val items = listOf(
            LedgerOrderItem("ID1", "果凍", 3, amount("45.5")),
            LedgerOrderItem("ID2", "餅乾", 1, amount("120")),
        )
        val session = newSession {
            it.copy(items = formOrder().copy(items = items).toEditInput(emptyList()).items)
        }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(items, order.items)
    }

    /** 驗證新訂單沒有填的欄位使用預設值，費用帶入套用於新訂單的項目 */
    @Test
    fun orderToSave_新訂單欄位為空_使用預設值() {
        // Given
        val session = newSession { it }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals("BL-DRAFT-1", order.id)
        assertEquals(LedgerCustomer("未命名客戶", "未命", CustomerTier.NEW), order.customer)
        assertEquals("未指定", order.orderSource)
        assertEquals(listOf("未分類"), order.categories)
        assertEquals("", order.paymentMethod)
        assertEquals(OrderStatus.QUOTING, order.status)
        assertEquals(listOf(formFee("刷卡手續費", "0.015")), order.feeEntries)
    }

    /** 驗證新訂單的客戶縮寫取名稱開頭兩個字轉大寫，以 code point 計算 */
    @Test
    fun orderToSave_新訂單_由名稱取縮寫且分級為新客() {
        // Given
        val names = listOf("alice", "𠮷野家", "王")

        // When
        val customers = names.map { name ->
            newSession { it.copy(customerName = name) }.orderToSave(formCatalog).customer
        }

        // Then
        assertEquals(listOf("AL", "𠮷野", "王"), customers.map { it.initials })
        assertEquals(listOf(CustomerTier.NEW, CustomerTier.NEW, CustomerTier.NEW), customers.map { it.tier })
    }

    /** 驗證合併的訂單沿用主訂單的客戶縮寫與分級，記下兩筆來源 */
    @Test
    fun orderToSave_合併_沿用主訂單的縮寫與分級() {
        // Given
        val primary = formOrder(id = "O1").copy(customer = LedgerCustomer("王小明", "AB", CustomerTier.VIP))
        val secondary = formOrder(id = "O2")
        val input = primary.toEditInput(emptyList()).copy(customerName = "王大明")
        val session = OrderEditSession(OrderEditMode.Merge("BL-DRAFT-1", listOf(primary, secondary)), input, input)

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(LedgerCustomer("王大明", "AB", CustomerTier.VIP), order.customer)
        assertEquals(listOf("O1", "O2"), order.mergedSourceIds)
        assertEquals("BL-DRAFT-1", order.id)
    }

    // spectra-scenario: order-reconciliation-status / Changing an order to an unclassified payment method clears the status
    /** 驗證非無卡付款時折抵與補款歸零，沒有分類的付款方式清空對帳狀態 */
    @Test
    fun orderToSave_非無卡付款_無卡金額歸零且清空對帳狀態() {
        // Given
        val session = paymentSession("信用卡")

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(listOf(amount("0"), amount("0")), order.cardlessAmounts())
        assertEquals("", order.reconciliationStatus)
    }

    // spectra-scenario: order-reconciliation-status / A still-classified payment method keeps the status
    /** 驗證無卡付款保留折抵與補款，無卡與轉帳都保留去掉前後空白的對帳狀態 */
    @Test
    fun orderToSave_有分類的付款方式_保留對帳狀態() {
        // Given
        val cardless = paymentSession("無卡分期")
        val bankTransfer = paymentSession("銀行轉帳")

        // When
        val orders = listOf(cardless, bankTransfer).map { it.orderToSave(formCatalog) }

        // Then
        assertEquals(listOf(amount("200"), amount("50")), orders[0].cardlessAmounts())
        assertEquals(listOf(amount("0"), amount("0")), orders[1].cardlessAmounts())
        assertEquals(listOf("待對帳", "待對帳"), orders.map { it.reconciliationStatus })
    }

    /** 驗證比例費用限制在 0 到 1，固定金額費用不小於 0 */
    @Test
    fun orderToSave_費用超出範圍_限制在有效範圍() {
        // Given
        val fees = listOf(formFee("平台手續費", "-0.5"), formFee("金流手續費", "1.5"), formFee("包材費", "-10"))
        val session = existing(formOrder()) { it.copy(fees = fees.map(::feeInput)) }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(listOf(amount("0"), amount("1"), amount("0")), order.feeEntries.map { it.value })
    }

    /** 驗證負的金額改成 0 */
    @Test
    fun orderToSave_金額為負_改成零() {
        // Given
        val session = existing(formOrder(paymentMethod = "無卡分期")) {
            it.copy(
                itemCost = numberInput(amount("-1")),
                domesticShipping = numberInput(amount("-2")),
                internationalShipping = numberInput(amount("-3")),
                foreignDomesticShipping = numberInput(amount("-4")),
                chargedAmount = numberInput(amount("-5")),
                cardlessDeductionAmount = numberInput(amount("-6")),
                cardlessSupplementAmount = numberInput(amount("-7")),
            )
        }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        val amounts = listOf(
            order.itemCost,
            order.domesticShipping,
            order.internationalShipping,
            order.foreignDomesticShipping,
            order.chargedAmount,
        ) + order.cardlessAmounts()
        assertEquals(List(7) { amount("0") }, amounts)
    }

    /** 驗證類別與開團名稱去掉前後空白、空字串與重複並保留順序，備註只剩空白時存成空字串 */
    @Test
    fun orderToSave_名稱含空白或重複_整理並保留順序() {
        // Given
        val session = existing(formOrder(notes = "原本的備註")) {
            it.copy(
                categories = listOf(" 玩具 ", "食品", "玩具", ""),
                campaignNames = listOf(" 春季團", "春季團 ", "夏季團"),
                notes = "   ",
            )
        }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(listOf("玩具", "食品"), order.categories)
        assertEquals(listOf("春季團", "夏季團"), order.campaignNames)
        assertEquals("", order.notes)
    }

    /** 驗證只改備註時保留訂單原本的費用快照 */
    @Test
    fun orderToSave_只改備註_保留費用快照() {
        // Given
        val base = formOrder(
            feeEntries = listOf(
                formFee("平台手續費", "0.0456", FeeEntryOrigin.ORDER_SOURCE),
                formFee("包材費", "30"),
            ),
        )
        val session = existing(base) { it.copy(notes = "新備註") }

        // When
        val order = session.orderToSave(formCatalog)

        // Then
        assertEquals(base.feeEntries, order.feeEntries)
        assertEquals("新備註", order.notes)
    }

    /** 驗證新增訂單一定連照片寫入 */
    @Test
    fun saveRequest_新增訂單_帶暫存照片() {
        // Given
        val session = newSession {
            it.copy(photos = listOf(OrderEditPhoto.Staged("P1", "/staging/1.jpg")))
        }

        // When
        val request = session.saveRequest(formCatalog)

        // Then
        val input: OrderInput = assertIs<OrderSaveRequest.Create>(request).input
        assertEquals(listOf<PhotoInput>(PhotoInput.Staged("/staging/1.jpg")), input.photos)
    }

    /**
     * 編輯既有訂單的內容
     *
     * @param order 既有訂單
     * @param change 使用者的修改
     * @return 以訂單為基底的內容
     */
    private fun existing(order: LedgerOrder, change: (OrderEditInput) -> OrderEditInput): OrderEditSession {
        val input = order.toEditInput(emptyList())
        return OrderEditSession(OrderEditMode.Existing(order, emptyList()), change(input), input)
    }

    /**
     * 新增訂單的內容
     *
     * @param change 使用者的修改
     * @return 編號是 `BL-DRAFT-1` 的新訂單內容
     */
    private fun newSession(change: (OrderEditInput) -> OrderEditInput): OrderEditSession {
        val session = newOrderSession(
            orderId = "BL-DRAFT-1",
            campaignName = null,
            currencyCode = "TWD",
            now = taipeiTime("2026-05-12T10:00:42"),
            catalog = formCatalog,
            collator = formCollator,
        )
        return session.copy(input = change(session.input))
    }

    /**
     * 帶折抵、補款與對帳狀態，付款方式換成 [method] 的內容
     *
     * @param method 付款方式名稱
     * @return 編輯既有訂單的內容
     */
    private fun paymentSession(method: String): OrderEditSession = existing(
        formOrder(
            cardlessDeductionAmount = "200",
            cardlessSupplementAmount = "50",
            reconciliationStatus = " 待對帳 ",
        ),
    ) { it.copy(paymentMethod = method) }

    /**
     * 無卡付款的兩個金額
     *
     * @return 依序是折抵與補款
     */
    private fun LedgerOrder.cardlessAmounts() = listOf(cardlessDeductionAmount, cardlessSupplementAmount)
}
