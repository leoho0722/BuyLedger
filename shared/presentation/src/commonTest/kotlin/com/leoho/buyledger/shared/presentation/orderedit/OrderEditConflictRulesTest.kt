package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 每個欄位各一種「別處的修改」 */
private val currentChanges: Map<OrderEditField, (LedgerOrder) -> LedgerOrder> = mapOf(
    OrderEditField.CUSTOMER_NAME to { it.copy(customer = it.customer.copy(name = "別人")) },
    OrderEditField.ORDER_SOURCE to { it.copy(orderSource = "官網") },
    OrderEditField.CATEGORIES to { it.copy(categories = listOf("玩具")) },
    OrderEditField.DATE to { it.copy(date = taipeiTime("2026-05-11T09:30:15")) },
    OrderEditField.STATUS to { it.copy(status = OrderStatus.CONFIRMED) },
    OrderEditField.CURRENCY to { it.copy(currency = CurrencyCode("JPY")) },
    OrderEditField.PAYMENT_METHOD to { it.copy(paymentMethod = "無卡分期") },
    OrderEditField.RECONCILIATION_STATUS to { it.copy(reconciliationStatus = "待對帳") },
    OrderEditField.CHARGED_AMOUNT to { it.copy(chargedAmount = amount("2000")) },
    OrderEditField.CARDLESS_DEDUCTION to { it.copy(cardlessDeductionAmount = amount("1")) },
    OrderEditField.CARDLESS_SUPPLEMENT to { it.copy(cardlessSupplementAmount = amount("1")) },
    OrderEditField.CAMPAIGNS to { it.copy(campaignNames = listOf("春季團")) },
    OrderEditField.PAYMENT_RECEIPT_STATUS to { it.copy(paymentReceiptStatus = PaymentReceiptStatus.RECEIVED) },
    OrderEditField.ITEM_COST to { it.copy(itemCost = amount("301")) },
    OrderEditField.FOREIGN_DOMESTIC_SHIPPING to { it.copy(foreignDomesticShipping = amount("21")) },
    OrderEditField.INTERNATIONAL_SHIPPING to { it.copy(internationalShipping = amount("81")) },
    OrderEditField.DOMESTIC_SHIPPING to { it.copy(domesticShipping = amount("61")) },
    OrderEditField.FEES to { it.copy(feeEntries = listOf(formFee("包材費", "30"))) },
    OrderEditField.ITEMS to { it.copy(items = emptyList()) },
    OrderEditField.NOTES to { it.copy(notes = "別處的備註") },
)

/** 測試衝突比對的欄位，以及以目前內容繼續的結果 */
class OrderEditConflictRulesTest {

    /** 驗證每個欄位單獨改變時只列出那一個欄位 */
    @Test
    fun conflictFields_只改一個欄位_只列出該欄位() {
        // Given
        val base = formOrder()
        val session = session(base)

        // When
        val listed = currentChanges.mapValues { (_, change) ->
            session.conflictFields(OrderSnapshot(change(base), emptyList())).map { it.field }
        }
        val photos = session.conflictFields(OrderSnapshot(base, listOf(photoRef("b")))).map { it.field }

        // Then
        assertEquals(currentChanges.mapValues { listOf(it.key) }, listed)
        assertEquals(listOf(OrderEditField.PHOTOS), photos)
        assertEquals(OrderEditField.entries.toSet(), currentChanges.keys + OrderEditField.PHOTOS)
    }

    /** 驗證內容相同或只有表單上看不到的內容不同時不列欄位，金額只比數值 */
    @Test
    fun conflictFields_表單內容相同_空清單() {
        // Given
        val base = formOrder()
        val current = base.copy(
            customer = LedgerCustomer("王小明", "XX", CustomerTier.VIP),
            chargedAmount = amount("1000.00"),
        )

        // When
        val fields = session(base).conflictFields(OrderSnapshot(current, emptyList()))

        // Then
        assertTrue(fields.isEmpty())
    }

    /** 驗證以目前內容繼續時，改過的欄位保留輸入，其餘換成目前內容並以它為基底 */
    @Test
    fun continuing_改過的欄位保留輸入_其餘換成目前內容() {
        // Given
        val base = formOrder()
        val session = session(base).let {
            it.copy(input = it.input.copy(customerName = "我改的"))
        }
        val current = formOrder(customerName = "別處改的", notes = "別處備註")

        // When
        val rebased = session.continuing(OrderSnapshot(current, emptyList()), formCatalog, formCollator)

        // Then
        assertEquals("我改的", rebased.session.input.customerName)
        assertEquals("別處備註", rebased.session.input.notes)
        assertEquals(OrderEditMode.Existing(current, emptyList()), rebased.session.mode)
        assertEquals("別處改的", rebased.session.initial.customerName)
        assertEquals(0, rebased.unavailablePhotoCount)
    }

    /** 驗證改過照片時移除目前訂單已經沒有的照片並回報張數，剛挑選的照片保留 */
    @Test
    fun continuing_改過照片_移除已經沒有的照片() {
        // Given
        val session = session(formOrder(), photoHashes = listOf("a", "b", "c")).let {
            val kept = it.input.photos.drop(1) + OrderEditPhoto.Staged("P1", "/staging/1.jpg")
            it.copy(input = it.input.copy(photos = kept), hasEditedPhotos = true)
        }

        // When
        val current = OrderSnapshot(formOrder(), listOf(photoRef("a"), photoRef("c")))
        val rebased = session.continuing(current, formCatalog, formCollator)

        // Then
        assertEquals(
            listOf("c", "P1"),
            rebased.session.input.photos
                .map { it.id },
        )
        assertEquals(1, rebased.unavailablePhotoCount)
        assertEquals(listOf("a", "c"), rebased.session.initial.photoKeys())
    }

    /** 驗證沒改照片時換成目前訂單的照片 */
    @Test
    fun continuing_沒改照片_換成目前的照片() {
        // Given
        val session = session(formOrder(), photoHashes = listOf("a"))

        // When
        val rebased = session.continuing(OrderSnapshot(formOrder(), listOf(photoRef("b"))), formCatalog, formCollator)

        // Then
        assertEquals(
            listOf("b"),
            rebased.session.input.photos
                .map { it.id },
        )
        assertEquals(false, rebased.session.hasEditedPhotos)
    }

    // spectra-scenario: order-write-ordering / Continuing after the order was merged elsewhere
    /** 驗證訂單已在別處合併時狀態維持已合併，使用者改過的其他欄位仍保留 */
    @Test
    fun continuing_目前訂單已合併_狀態採用目前內容() {
        // Given
        val session = session(formOrder()).let {
            it.copy(input = it.input.copy(status = OrderStatus.PURCHASED, notes = "我的備註"))
        }

        // When
        val rebased = listOf(OrderStatus.MERGED, OrderStatus.CONFIRMED).map { status ->
            val current = OrderSnapshot(formOrder(status = status), emptyList())
            session.continuing(current, formCatalog, formCollator).session.input
        }

        // Then
        assertEquals(listOf(OrderStatus.MERGED, OrderStatus.PURCHASED), rebased.map { it.status })
        assertEquals(listOf("我的備註", "我的備註"), rebased.map { it.notes })
    }

    /** 驗證開啟時就是已合併的訂單，使用者改回其他狀態後遇到衝突時保留改過的狀態 */
    @Test
    fun continuing_開啟時已合併_保留改過的狀態() {
        // Given
        val merged = formOrder(status = OrderStatus.MERGED)
        val session = session(merged).let { it.copy(input = it.input.copy(status = OrderStatus.PURCHASED)) }

        // When
        val current = OrderSnapshot(merged.copy(notes = "別處的備註"), emptyList())
        val rebased = session.continuing(current, formCatalog, formCollator)

        // Then
        assertEquals(OrderStatus.PURCHASED, rebased.session.input.status)
        assertEquals("別處的備註", rebased.session.input.notes)
    }

    /** 驗證別處換了訂單來源、我換了付款方式而新的來源不接受時，要求重新選擇，費用改用新來源的設定 */
    @Test
    fun continuing_別處的來源不接受我的付款方式_要求重新選擇() {
        // Given
        val fees = listOf(
            formFee("平台手續費", "0.05", FeeEntryOrigin.ORDER_SOURCE),
            formFee("金流手續費", "0.02", FeeEntryOrigin.PAYMENT_METHOD),
        )
        val session = session(formOrder(feeEntries = fees)).selectingPaymentMethod("銀行轉帳", formCatalog, formCollator)
        assertEquals(fees.take(1), session.input.feeEntries)

        // When
        val current = OrderSnapshot(formOrder(orderSource = "官網"), emptyList())
        val rebased = session.continuing(current, formCatalog, formCollator).session

        // Then
        assertEquals("官網", rebased.input.orderSource)
        assertEquals("", rebased.input.paymentMethod)
        assertTrue(rebased.input.feeEntries.isEmpty())
        assertTrue(rebased.needsPaymentMethodSelection)
        assertFalse(rebased.canSave(formCatalog))
        assertTrue(rebased.selectingPaymentMethod("信用卡", formCatalog, formCollator).canSave(formCatalog))
    }

    /** 驗證我換了訂單來源、別處換了付款方式而我的來源不接受時，要求重新選擇，我改過的來源費用保留 */
    @Test
    fun continuing_我的來源不接受別處的付款方式_保留來源費用() {
        // Given
        val opened = session(formOrder(orderSource = "官網"))
        val session = opened.selectingOrderSource("蝦皮", formCatalog, formCollator).let {
            it.copy(input = it.input.replacingFeeValue("平台手續費", "4"))
        }
        assertEquals(2, session.input.feeEntries.size)

        // When
        val current = OrderSnapshot(formOrder(orderSource = "官網", paymentMethod = "現金"), emptyList())
        val rebased = session.continuing(current, formCatalog, formCollator).session

        // Then
        assertEquals("蝦皮", rebased.input.orderSource)
        assertEquals("", rebased.input.paymentMethod)
        assertEquals(
            listOf(formFee("平台手續費", "0.04", FeeEntryOrigin.ORDER_SOURCE)),
            rebased.input.feeEntries,
        )
        assertTrue(rebased.needsPaymentMethodSelection)
    }

    /** 驗證我的來源接受別處的付款方式，或組合和目前訂單相同時，不要求重新選擇 */
    @Test
    fun continuing_組合被接受或已經保存過_維持付款方式() {
        // Given
        val accepted = session(formOrder(orderSource = "官網")).selectingOrderSource("蝦皮", formCatalog, formCollator)
        val unconfigured = session(formOrder(orderSource = "IG")).let {
            it.copy(input = it.input.copy(notes = "我的備註"))
        }

        // When
        val rebased = listOf(
            accepted.continuing(
                OrderSnapshot(formOrder(orderSource = "官網", paymentMethod = "無卡分期"), emptyList()),
                formCatalog,
                formCollator,
            ),
            unconfigured.continuing(
                OrderSnapshot(formOrder(orderSource = "IG"), emptyList()),
                formCatalog,
                formCollator,
            ),
        ).map { it.session }

        // Then
        assertEquals(
            listOf("蝦皮" to "無卡分期", "IG" to "信用卡"),
            rebased.map { it.input.orderSource to it.input.paymentMethod },
        )
        assertEquals(listOf(false, false), rebased.map { it.needsPaymentMethodSelection })
        assertEquals(listOf(true, true), rebased.map { it.canSave(formCatalog) })
    }

    /**
     * 剛開啟、還沒修改的編輯內容
     *
     * @param base 開啟時的訂單
     * @param photoHashes 開啟時的照片雜湊
     * @return 以訂單為基底的內容
     */
    private fun session(base: LedgerOrder, photoHashes: List<String> = emptyList()): OrderEditSession {
        val input = base.toEditInput(photoHashes.map(::photoRef))
        return OrderEditSession(OrderEditMode.Existing(base, photoHashes), input, input)
    }
}
