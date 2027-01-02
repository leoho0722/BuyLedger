package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.domain.displayId
import com.leoho.buyledger.shared.presentation.OrderStatusOption
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試訂單表單的欄位、日期、付款方式、費用與商品 */
class OrderEditStoreInputTest {

    /** 驗證欄位的輸入寫進表單並標示已修改 */
    @Test
    fun send_欄位輸入_更新表單並標示已修改() = existingOrderTest(formOrder()) {
        // Given / When
        send(
            OrderEditIntent.CustomerNameChanged("新名稱"),
            OrderEditIntent.StatusSelected(OrderStatus.CONFIRMED),
            OrderEditIntent.ReceiptStatusSelected(PaymentReceiptStatus.RECEIVED),
            OrderEditIntent.NotesChanged("備註"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.ITEM_COST, "120"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.DOMESTIC_SHIPPING, "61"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.INTERNATIONAL_SHIPPING, "81"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.FOREIGN_DOMESTIC_SHIPPING, "21"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "1500"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_SUPPLEMENT, "7"),
        )

        // Then
        assertEquals("新名稱", form.customerName)
        assertEquals(OrderStatus.CONFIRMED, form.status)
        assertEquals(PaymentReceiptStatus.RECEIVED, form.paymentReceiptStatus)
        assertEquals("備註", form.notes)
        val amounts = listOf(
            form.itemCost,
            form.domesticShipping,
            form.internationalShipping,
            form.foreignDomesticShipping,
            form.chargedAmount,
            form.cardlessSupplementAmount,
        )
        assertEquals(listOf("120", "61", "81", "21", "1500", "7"), amounts.map { it.value })
        assertTrue(flags.isDirty)
        assertEquals(formOrder().displayId, editor.originalDisplayId)
    }

    /** 驗證金額欄打到一半時保留文字，數值是目前讀得出的部分，讀不出時沿用上一個；不是數字的輸入不套用 */
    @Test
    fun send_金額欄輸入中_保留文字並讀出目前的數值() = orderEditTest {
        // Given
        fun type(text: String): OrderEditNumber {
            send(OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, text))
            return form.chargedAmount
        }

        // When
        val typed = listOf("12", "12.", "12.5", "12.", ".", ".5", "-.5", "", "abc", "1e5", "-").map(::type)

        // Then
        assertEquals(
            listOf(
                OrderEditNumber("12", "12"),
                OrderEditNumber("12.", "12"),
                OrderEditNumber("12.5", "12.5"),
                OrderEditNumber("12.", "12"),
                OrderEditNumber(".", "12"),
                OrderEditNumber(".5", "0.5"),
                OrderEditNumber("-.5", "-0.5"),
                OrderEditNumber("", "-0.5"),
                OrderEditNumber("", "-0.5"),
                OrderEditNumber("", "-0.5"),
                OrderEditNumber("-", "-0.5"),
            ),
            typed,
        )
        assertNull(editor.originalDisplayId)
    }

    /** 驗證改過的欄位改回原值後不算修改，金額只比數值 */
    @Test
    fun send_改回原值_不算修改() = existingOrderTest(formOrder()) {
        // Given
        send(
            OrderEditIntent.CustomerNameChanged("別的名稱"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "1"),
        )
        assertTrue(flags.isDirty)

        // When
        send(
            OrderEditIntent.CustomerNameChanged("王小明"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "1000.0"),
        )

        // Then
        assertFalse(flags.isDirty)
    }

    // spectra-scenario: sheet-dismissal-safeguard / Re-selecting the same date does not make the order editor dirty
    // spectra-scenario: sheet-dismissal-safeguard / Moving the order time away and back leaves the editor clean
    /** 驗證日期只比到分鐘，新的分鐘帶入現在的秒數，選回開啟時那一分鐘時還原原值 */
    @Test
    fun send_選擇日期_以分鐘比較並可還原() = existingOrderTest(formOrder()) {
        // Given
        fun pick(time: String) {
            send(OrderEditIntent.DateChanged(taipeiTime(time).toEpochMilliseconds()))
        }
        val opened = taipeiTime("2026-05-10T09:30:15").toEpochMilliseconds()
        val moved = taipeiTime("2026-05-11T09:30:42").toEpochMilliseconds()

        // When / Then
        pick("2026-05-10T09:30:00")
        assertEquals(opened, form.dateEpochMillis)
        assertFalse(flags.isDirty)

        pick("2026-05-11T09:30:00")
        assertEquals(moved, form.dateEpochMillis)
        assertTrue(flags.isDirty)

        clock.instant = taipeiTime("2026-05-12T10:05:07")
        pick("2026-05-11T09:30:59")
        assertEquals(moved, form.dateEpochMillis)

        pick("2026-05-10T09:30:00")
        assertEquals(opened, form.dateEpochMillis)
        assertFalse(flags.isDirty)
    }

    /** 驗證一般訂單不提供已合併，已合併的舊訂單保留並可改成其他狀態 */
    @Test
    fun send_選擇狀態_只接受可以選的狀態() = existingOrderTest(formOrder()) {
        // Given
        assertFalse(OrderStatusOption(OrderStatus.MERGED) in editor.options.statuses)

        // When
        send(OrderEditIntent.StatusSelected(OrderStatus.MERGED))

        // Then
        assertEquals(OrderStatus.QUOTING, form.status)
    }

    /** 驗證狀態是已合併的訂單保留這個選項並可以改回其他狀態 */
    @Test
    fun send_已合併的舊訂單_可以改回其他狀態() = existingOrderTest(formOrder(status = OrderStatus.MERGED)) {
        // Given
        assertTrue(OrderStatusOption(OrderStatus.MERGED) in editor.options.statuses)
        assertTrue(OrderStatusOption(OrderStatus.PURCHASED) in editor.options.statuses)

        // When
        send(OrderEditIntent.StatusSelected(OrderStatus.PURCHASED))

        // Then
        assertEquals(OrderStatus.PURCHASED, form.status)
    }

    // spectra-scenario: order-editor-options / The picker lists only accepted payment methods
    // spectra-scenario: order-fee-items / Selecting the order source and payment method brings in their fees
    /** 驗證付款方式只列目前訂單來源接受的，選來源與付款方式時帶入各自的費用 */
    @Test
    fun send_選訂單來源與付款方式_帶入費用() = orderEditTest {
        // Given
        assertTrue(editor.options.paymentMethods.isEmpty())
        assertFalse(flags.isPaymentMethodSelectable)
        send(OrderEditIntent.PickerOpened(OrderEditPicker.PAYMENT_METHOD))
        assertNull(content.presentedPicker)

        // When
        send(OrderEditIntent.OrderSourceSelected("蝦皮"))

        // Then
        assertTrue(flags.isPaymentMethodSelectable)
        assertFalse(flags.needsPaymentMethodSelection)
        assertEquals(listOf("信用卡", "無卡分期", "銀行轉帳"), editor.options.paymentMethods)
        assertEquals(listOf("平台手續費" to "5"), form.sourceFees.shown())
        assertEquals(listOf("刷卡手續費" to "1.5"), form.otherFees.shown())

        send(OrderEditIntent.PaymentMethodSelected("信用卡"))
        assertEquals(listOf("平台手續費" to "5", "金流手續費" to "2"), form.sourceFees.shown())
        assertEquals(
            listOf(FeeEntryOrigin.ORDER_SOURCE, FeeEntryOrigin.PAYMENT_METHOD),
            form.sourceFees.map { it.origin },
        )
        assertEquals(listOf("刷卡手續費" to "1.5"), form.otherFees.shown())
    }

    // spectra-scenario: order-fee-items / Switching between sources
    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /** 驗證換來源時接受的付款方式保留並換費用，不接受時清空，重新選擇之前不能儲存 */
    @Test
    fun send_換訂單來源_保留或清空付款方式() = orderEditTest {
        // Given
        fillRequiredFields()
        send(OrderEditIntent.PaymentMethodSelected("信用卡"))

        // When
        send(OrderEditIntent.OrderSourceSelected("官網"))

        // Then
        assertEquals("信用卡", form.paymentMethod)
        assertEquals(listOf("信用卡"), editor.options.paymentMethods)
        assertEquals(listOf("金流手續費" to "2.75"), form.sourceFees.shown())
        assertFalse(flags.needsPaymentMethodSelection)

        send(OrderEditIntent.OrderSourceSelected("IG"))
        assertEquals("", form.paymentMethod)
        assertTrue(form.sourceFees.isEmpty())
        assertTrue(flags.needsPaymentMethodSelection)
        assertFalse(flags.canSave)

        send(OrderEditIntent.OrderSourceSelected("IG"), OrderEditIntent.SaveTapped)
        assertTrue(flags.needsPaymentMethodSelection)
        assertTrue(orderEdits.calls.isEmpty())

        send(OrderEditIntent.PaymentMethodSelected("銀行轉帳"))
        assertFalse(flags.needsPaymentMethodSelection)
        send(OrderEditIntent.SaveTapped)
        assertEquals(1, orderEdits.calls.size)
    }

    /** 驗證選到目前已選的訂單來源或付款方式時，改過的費用維持原樣 */
    @Test
    fun send_選到目前的來源與付款方式_費用不變() = orderEditTest {
        // Given
        send(
            OrderEditIntent.OrderSourceSelected("蝦皮"),
            OrderEditIntent.PaymentMethodSelected("信用卡"),
            OrderEditIntent.FeeValueChanged("金流手續費", "3"),
        )

        // When
        send(OrderEditIntent.PaymentMethodSelected("信用卡"), OrderEditIntent.OrderSourceSelected("蝦皮"))

        // Then
        assertEquals("信用卡", form.paymentMethod)
        assertEquals(listOf("平台手續費" to "5", "金流手續費" to "3"), form.sourceFees.shown())
    }

    // spectra-scenario: order-fee-items / A brought-in fee replaces a same-name entry
    /** 驗證帶入的費用取代同名的其他費用 */
    @Test
    fun send_帶入同名費用_以來源設定取代() = orderEditTest {
        // Given
        send(OrderEditIntent.FeeItemSelected("平台手續費"))
        assertEquals(listOf("刷卡手續費" to "1.5", "平台手續費" to "0"), form.otherFees.shown())

        // When
        send(OrderEditIntent.OrderSourceSelected("蝦皮"))

        // Then
        assertEquals(listOf("平台手續費" to "5"), form.sourceFees.shown())
        assertEquals(listOf("刷卡手續費" to "1.5"), form.otherFees.shown())
    }

    /** 驗證訂單的付款組合沒有設定時照原樣顯示，不算修改而且可以儲存 */
    @Test
    fun send_既有訂單組合沒有設定_照原樣顯示() = existingOrderTest(
        formOrder(orderSource = "IG", feeEntries = listOf(formFee("金流手續費", "0.02", FeeEntryOrigin.PAYMENT_METHOD))),
    ) {
        // Given / When 開啟表單
        // Then
        assertEquals("信用卡", form.paymentMethod)
        assertEquals(listOf("金流手續費" to "2"), form.sourceFees.shown())
        assertTrue(form.otherFees.isEmpty())
        assertFalse(flags.isDirty)
        assertTrue(flags.canSave)
    }

    // spectra-scenario: order-editor-options / Entries appear in the section of their origin
    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /** 驗證費用依來源分兩區，只能加入還沒有的項目，比例提示依各區有沒有比例費用 */
    @Test
    fun send_加入與刪除費用_分區與提示() = orderEditTest {
        // Given
        assertEquals(listOf("包材費", "平台手續費", "金流手續費"), editor.options.feeItems)
        send(OrderEditIntent.FeeItemSelected("刷卡手續費"))
        assertFalse(flags.isDirty)

        // When
        send(OrderEditIntent.FeeItemSelected("包材費"))

        // Then
        assertEquals(listOf("刷卡手續費" to "1.5", "包材費" to "30"), form.otherFees.shown())
        assertEquals(FeeEntryOrigin.OTHER, form.otherFees.last().origin)
        assertEquals(listOf("平台手續費", "金流手續費"), editor.options.feeItems)
        assertTrue(flags.hasOtherFeeRate)
        assertFalse(flags.hasSourceFeeRate)

        send(OrderEditIntent.FeeDeleted("刷卡手續費"), OrderEditIntent.OrderSourceSelected("蝦皮"))
        assertFalse(flags.hasOtherFeeRate)
        assertTrue(flags.hasSourceFeeRate)

        send(OrderEditIntent.FeeDeleted("平台手續費"), OrderEditIntent.FeeDeleted("包材費"))
        assertTrue(form.sourceFees.isEmpty() && form.otherFees.isEmpty())
        assertFalse(flags.hasSourceFeeRate || flags.hasOtherFeeRate)
    }

    /** 驗證手續費區只有固定金額時不提示百分比的計算方式 */
    @Test
    fun send_手續費區只有固定金額_不顯示比例提示() = existingOrderTest(
        formOrder(feeEntries = listOf(formFee("包材費", "30", FeeEntryOrigin.ORDER_SOURCE))),
    ) {
        // Given / When 開啟表單
        // Then
        assertEquals(listOf("包材費" to "30"), form.sourceFees.shown())
        assertFalse(flags.hasSourceFeeRate)
    }

    /** 驗證刪除訂單原有的費用會移除該筆並算修改 */
    @Test
    fun send_刪除原有費用_移除並標示已修改() = existingOrderTest(
        formOrder(
            feeEntries = listOf(
                formFee("平台手續費", "0.05", FeeEntryOrigin.ORDER_SOURCE),
                formFee("包材費", "30"),
            ),
        ),
    ) {
        // Given
        assertFalse(flags.isDirty)

        // When
        send(OrderEditIntent.FeeDeleted("平台手續費"))

        // Then
        assertTrue(form.sourceFees.isEmpty())
        assertEquals(listOf("包材費" to "30"), form.otherFees.shown())
        assertTrue(flags.isDirty)
    }

    // spectra-scenario: order-editor-options / A two-decimal percentage is stored exactly
    /** 驗證百分比捨入到兩位小數後存成小數，中點遠離零，欄位顯示捨入後的值 */
    @Test
    fun send_輸入百分比_捨入兩位後存成小數() = orderEditTest {
        // Given
        val cases = listOf(
            Triple("4.56", "0.0456", "4.56"),
            Triple("1.5", "0.015", "1.5"),
            Triple("2.8", "0.028", "2.8"),
            Triple("4.567", "0.0457", "4.57"),
            Triple("4.565", "0.0457", "4.57"),
            Triple("-4.565", "-0.0457", "-4.57"),
        )

        cases.forEach { (typed, stored, shown) ->
            // When
            send(OrderEditIntent.FeeValueChanged("刷卡手續費", typed))

            // Then
            val entry = store.state.value.model.session
                ?.input
                ?.feeEntries
                ?.single()
            assertEquals(amount(stored), entry?.value, typed)
            assertEquals(OrderEditNumber(shown, shown), form.otherFees.single().value, typed)
        }
    }

    // spectra-scenario: order-editor-options / Viewing a rate field without editing it leaves the draft unchanged
    /** 驗證寫回目前顯示的百分比或不存在的費用名稱時不算修改 */
    @Test
    fun send_寫回目前的百分比_不算修改() = orderEditTest {
        // Given / When
        send(
            OrderEditIntent.FeeValueChanged("刷卡手續費", "1.5"),
            OrderEditIntent.FeeValueChanged("刷卡手續費", "1.50"),
            OrderEditIntent.FeeValueChanged("沒有的費用", "3"),
        )

        // Then
        assertFalse(flags.isDirty)
        assertEquals(
            "1.5",
            form.otherFees
                .single()
                .value.value,
        )
    }

    /** 驗證固定金額費用照輸入的金額保存 */
    @Test
    fun send_固定金額費用_原樣保存() = orderEditTest {
        // Given
        send(OrderEditIntent.FeeItemSelected("包材費"), OrderEditIntent.FeeDeleted("刷卡手續費"))

        // When
        send(OrderEditIntent.FeeValueChanged("包材費", "45.5"))

        // Then
        assertEquals(OrderEditNumber("45.5", "45.5"), form.otherFees.single().value)
        assertEquals(
            amount("45.5"),
            store.state.value.model.session
                ?.input
                ?.feeEntries
                ?.single()
                ?.value,
        )
    }

    // spectra-scenario: order-financial-formula / Excessive deduction is kept and blocks saving
    // spectra-scenario: order-financial-formula / Adjusting the deduction allows saving
    // spectra-scenario: order-financial-formula / Lowering the charged amount flags the deduction
    // spectra-scenario: order-financial-formula / Editing the charged amount keeps the deduction
    // spectra-scenario: order-financial-formula / A non-cardless payment method is not flagged
    /** 驗證超過收款金額的折抵保留輸入並擋下儲存，改其他欄位不影響，非無卡付款不標示 */
    @Test
    fun send_無卡折抵超額_保留輸入並禁止儲存() = orderEditTest {
        // Given
        fillRequiredFields()
        send(OrderEditIntent.PaymentMethodSelected("無卡分期"))

        // When
        send(
            OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "1000"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_DEDUCTION, "1200"),
            OrderEditIntent.SaveTapped,
            OrderEditIntent.NotesChanged("備註"),
            OrderEditIntent.ItemAddRequested,
        )

        // Then
        assertTrue(flags.isCardless)
        assertTrue(flags.isCardlessDeductionExceeded)
        assertFalse(flags.canSave)
        assertEquals("1200", form.cardlessDeductionAmount.value)
        assertTrue(orderEdits.calls.isEmpty())

        send(OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_DEDUCTION, "800"))
        assertFalse(flags.isCardlessDeductionExceeded)
        assertTrue(flags.canSave)

        send(OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "500"))
        assertTrue(flags.isCardlessDeductionExceeded)
        assertEquals("800", form.cardlessDeductionAmount.value)

        send(OrderEditIntent.PaymentMethodSelected("信用卡"))
        assertFalse(flags.isCardless)
        assertFalse(flags.isCardlessDeductionExceeded)
        assertTrue(flags.canSave)

        send(OrderEditIntent.PaymentMethodSelected("無卡分期"))
        assertEquals("800", form.cardlessDeductionAmount.value)
        assertTrue(flags.isCardlessDeductionExceeded)
    }

    /** 驗證付款方式從來不在主檔時視為沒有分類，不顯示對帳狀態、不標示超額，而且可以儲存 */
    @Test
    fun send_開啟付款方式不在主檔的訂單_視為沒有分類() = existingOrderTest(
        formOrder(paymentMethod = "舊付款方式", chargedAmount = "100", cardlessDeductionAmount = "200"),
    ) {
        // Given / When 開啟表單
        // Then
        assertEquals("舊付款方式", form.paymentMethod)
        assertFalse(flags.isCardless)
        assertFalse(flags.showsReconciliationStatus)
        assertFalse(flags.isCardlessDeductionExceeded)
        assertTrue(flags.canSave)
    }

    /** 驗證收款金額是負數而折抵是零時不算超額 */
    @Test
    fun send_收款金額為負而折抵為零_不算超額() = orderEditTest {
        // Given
        send(OrderEditIntent.OrderSourceSelected("蝦皮"), OrderEditIntent.PaymentMethodSelected("無卡分期"))

        // When
        send(OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "-5"))

        // Then
        assertFalse(flags.isCardlessDeductionExceeded)
    }

    // spectra-scenario: order-financial-formula / Existing over-cap data is flagged when opened
    /** 驗證既有訂單的折抵超過收款金額時保留原值並標示，不算修改 */
    @Test
    fun send_開啟超額的訂單_標示超額且不算修改() = existingOrderTest(
        formOrder(paymentMethod = "無卡分期", chargedAmount = "100", cardlessDeductionAmount = "200"),
    ) {
        // Given / When 開啟表單
        // Then
        assertEquals("200", form.cardlessDeductionAmount.value)
        assertTrue(flags.isCardlessDeductionExceeded)
        assertFalse(flags.canSave)
        assertFalse(flags.isDirty)
    }

    /** 驗證無卡補款不提高折抵上限 */
    @Test
    fun send_超額折抵搭配補款_仍禁止儲存() = existingOrderTest(
        formOrder(paymentMethod = "無卡分期", cardlessSupplementAmount = "200"),
    ) {
        // Given 收款 1000 元、補款 200 元的無卡訂單
        // When
        send(OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_DEDUCTION, "1500"))

        // Then
        assertTrue(flags.isCardlessDeductionExceeded)
        assertFalse(flags.canSave)
        assertEquals("1500", form.cardlessDeductionAmount.value)
    }

    // spectra-scenario: order-reconciliation-status / Cardless payment method reveals the row
    // spectra-scenario: order-reconciliation-status / Bank-transfer payment method reveals the row
    // spectra-scenario: order-reconciliation-status / Other payment method hides the row
    /** 驗證只有無卡或轉帳的付款方式顯示對帳狀態 */
    @Test
    fun send_選付款方式_依分類顯示對帳狀態() = orderEditTest {
        // Given
        send(OrderEditIntent.OrderSourceSelected("蝦皮"))

        // When
        val shown = listOf("無卡分期", "銀行轉帳", "信用卡").map { method ->
            send(OrderEditIntent.PaymentMethodSelected(method))
            flags.showsReconciliationStatus
        }

        // Then
        assertEquals(listOf(true, true, false), shown)
    }

    /** 驗證付款方式從主檔刪除後沿用原本的分類，重新選擇付款方式才換成新的分類 */
    @Test
    fun send_付款方式被刪除後重選_換成新的分類() = existingOrderTest(formOrder(paymentMethod = "無卡分期")) {
        // Given
        val paymentMethods = formCatalog.paymentMethods.filterNot { it.name == "無卡分期" }
        lookups.succeed(LookupCatalogReadResult(formCatalog.copy(paymentMethods = paymentMethods), emptyMap()))
        run()
        assertTrue(flags.isCardless)
        assertTrue(flags.showsReconciliationStatus)

        // When
        send(OrderEditIntent.PaymentMethodSelected("信用卡"))

        // Then
        assertFalse(flags.isCardless)
        assertFalse(flags.showsReconciliationStatus)
    }

    // spectra-scenario: order-reconciliation-status / Select an existing reconciliation status
    /** 驗證主檔沒有的對帳狀態仍列在選項裡，選擇後關閉選擇器 */
    @Test
    fun send_選對帳狀態_更新並關閉選擇器() = existingOrderTest(formOrder(reconciliationStatus = "舊狀態")) {
        // Given
        assertEquals(listOf("待對帳", "舊狀態"), editor.options.reconciliationStatuses)
        send(OrderEditIntent.PickerOpened(OrderEditPicker.RECONCILIATION_STATUS))

        // When
        send(OrderEditIntent.ReconciliationStatusSelected("待對帳"))

        // Then
        assertEquals("待對帳", form.reconciliationStatus)
        assertNull(content.presentedPicker)
    }

    /** 驗證一次只開一個選擇器，關閉選擇器不算修改 */
    @Test
    fun send_開關選擇器_一次一個且不算修改() = orderEditTest {
        // Given
        send(OrderEditIntent.PickerOpened(OrderEditPicker.ORDER_SOURCE))

        // When
        send(OrderEditIntent.PickerOpened(OrderEditPicker.CATEGORY))

        // Then
        assertEquals(OrderEditPicker.ORDER_SOURCE, content.presentedPicker)
        send(OrderEditIntent.PickerDismissed)
        assertNull(content.presentedPicker)
        assertFalse(flags.isDirty)
    }

    /** 驗證幣別、來源與類別選好後關閉選擇器 */
    @Test
    fun send_單選_套用並關閉選擇器() = orderEditTest {
        // Given
        val selections = listOf(
            OrderEditPicker.CURRENCY to OrderEditIntent.CurrencySelected("JPY"),
            OrderEditPicker.ORDER_SOURCE to OrderEditIntent.OrderSourceSelected("蝦皮"),
            OrderEditPicker.CATEGORY to OrderEditIntent.CategorySelected("玩具"),
        )

        // When
        val presented = selections.map { (picker, selection) ->
            send(OrderEditIntent.PickerOpened(picker), selection)
            content.presentedPicker
        }

        // Then
        assertEquals(listOf<OrderEditPicker?>(null, null, null), presented)
        assertEquals("JPY", form.currencyCode)
        assertEquals("蝦皮", form.orderSource)
        assertEquals(listOf("玩具"), form.categories)
    }

    /** 驗證一般訂單選類別時只留新選的那一個 */
    @Test
    fun send_一般訂單選類別_只留新選的() = existingOrderTest(formOrder(categories = listOf("食品", "玩具"))) {
        // Given
        assertFalse(flags.isMergeContext)

        // When
        send(OrderEditIntent.CategorySelected("玩具"))

        // Then
        assertEquals(listOf("玩具"), form.categories)
    }

    /** 驗證合併產生的訂單可以複選類別與開團，勾選時選擇器保持開啟，費用仍可修改 */
    @Test
    fun send_合併產生的訂單_複選類別與開團() = existingOrderTest(
        formOrder(mergedSourceIds = listOf("O1", "O2"), feeEntries = listOf(formFee("包材費", "30"))),
    ) {
        // Given
        assertTrue(flags.isMergeContext)
        send(OrderEditIntent.PickerOpened(OrderEditPicker.CATEGORY))

        // When
        send(OrderEditIntent.CategoryToggled("玩具"))

        // Then
        assertEquals(listOf("食品", "玩具"), form.categories)
        assertEquals(OrderEditPicker.CATEGORY, content.presentedPicker)
        send(
            OrderEditIntent.PickerDismissed,
            OrderEditIntent.PickerOpened(OrderEditPicker.CAMPAIGN),
            OrderEditIntent.CampaignToggled("春季團"),
            OrderEditIntent.CampaignToggled("夏季團"),
            OrderEditIntent.CampaignToggled("春季團"),
        )
        assertEquals(listOf("夏季團"), form.campaignNames)
        assertEquals(OrderEditPicker.CAMPAIGN, content.presentedPicker)
        send(OrderEditIntent.FeeValueChanged("包材費", "40"))
        assertEquals(
            "40",
            form.otherFees
                .single()
                .value.value,
        )
    }

    /** 驗證合併確認修改預填的費用數值後才算修改，取消時先確認 */
    @Test
    fun send_合併確認修改費用_標示已修改() = orderEditTest(
        seed = OrderEditSeed.Merge("O1", "O2", keptPhotoHashes = emptyList()),
        configure = {
            register(formOrder(id = "O1", feeEntries = listOf(formFee("包材費", "30"))))
            register(formOrder(id = "O2"))
        },
    ) {
        // Given
        assertFalse(flags.isDirty)
        assertEquals(listOf("包材費" to "30"), form.otherFees.shown())

        // When
        send(OrderEditIntent.FeeValueChanged("包材費", "40"), OrderEditIntent.CancelTapped)

        // Then
        assertEquals(listOf("包材費" to "40"), form.otherFees.shown())
        assertTrue(flags.isDirty)
        assertTrue(content.isDiscardConfirmationPresented)
    }

    /** 驗證一般訂單單選開團，選空白代表散單 */
    @Test
    fun send_單選開團_可改回散單() = existingOrderTest(formOrder(campaignNames = listOf("春季團"))) {
        // Given
        send(OrderEditIntent.CampaignSelected("夏季團"))
        assertEquals(listOf("夏季團"), form.campaignNames)

        // When
        send(OrderEditIntent.CampaignSelected(""))

        // Then
        assertTrue(form.campaignNames.isEmpty())
        assertTrue(flags.isDirty)
    }

    /** 驗證新增的商品是數量一、單價零，可以修改與依編號刪除 */
    @Test
    fun send_增修刪商品_保留其他商品順序() = existingOrderTest(formOrder()) {
        // Given
        send(OrderEditIntent.ItemAddRequested)
        assertEquals(
            OrderEditItem("ID1", "", OrderEditNumber("1", "1"), OrderEditNumber("0", "0")),
            form.items.last(),
        )

        // When
        send(
            OrderEditIntent.ItemNameChanged("ID1", "果凍"),
            OrderEditIntent.ItemQuantityChanged("ID1", "3"),
            OrderEditIntent.ItemUnitPriceChanged("ID1", "45.5"),
        )

        // Then
        assertEquals(
            OrderEditItem("ID1", "果凍", OrderEditNumber("3", "3"), OrderEditNumber("45.5", "45.5")),
            form.items.last(),
        )
        send(OrderEditIntent.ItemAddRequested)
        assertEquals(listOf("ITEM-1", "ID1", "ID2"), form.items.map { it.id })
        send(OrderEditIntent.ItemsDeleted(listOf("ID1")))
        assertEquals(listOf("ITEM-1", "ID2"), form.items.map { it.id })
        assertTrue(flags.isDirty)
    }

    /** 驗證商品數量限制在 1 到 999，清空時沿用上一個數量，不是整數的輸入不套用 */
    @Test
    fun send_商品數量_限制範圍() = existingOrderTest(formOrder()) {
        // Given
        fun type(text: String): OrderEditNumber {
            send(OrderEditIntent.ItemQuantityChanged("ITEM-1", text))
            return form.items.single().quantity
        }

        // When
        val typed = listOf("1000", "0", "", "1.5").map(::type)

        // Then
        assertEquals(
            listOf(
                OrderEditNumber("999", "999"),
                OrderEditNumber("1", "1"),
                OrderEditNumber("", "1"),
                OrderEditNumber("", "1"),
            ),
            typed,
        )
    }

    /**
     * 開啟編輯 [order] 的表單
     *
     * @param order 要編輯的訂單
     * @param body 測試內容
     * @return 測試結果
     */
    private fun existingOrderTest(order: LedgerOrder, body: OrderEditHarness.() -> Unit) = orderEditTest(
        seed = OrderEditSeed.Existing(order.id),
        configure = { register(order) },
        body = body,
    )

    /**
     * 費用的名稱與顯示數值
     *
     * @return 依顯示順序的名稱與數值
     */
    private fun List<OrderEditFee>.shown(): List<Pair<String, String>> = map { it.name to it.value.value }
}
