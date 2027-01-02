package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 平台交付的值型別轉成領域型別；每個欄位的值都不同，對調時才看得出來 */
class RawLedgerRecordMappingTest {

    /** 平台交來的訂單，含全部欄位與各種清單的項目 */
    private val rawOrder = RawOrder(
        id = "A1",
        customerName = "name",
        customerInitials = "N",
        customerTier = "vip",
        status = "purchased",
        currency = "JPY",
        dateEpochMillis = 1_700_000_000_123,
        items = listOf(RawOrderItem("I1", "item", quantity = 3, unitPrice = "1.5")),
        itemCost = "2",
        domesticShipping = "3",
        internationalShipping = "4",
        foreignDomesticShipping = "5",
        chargedAmount = "6",
        cardlessDeductionAmount = "7",
        cardlessSupplementAmount = "8",
        orderSource = "source",
        categories = listOf("category 2", "category 1"),
        paymentMethod = "method",
        notes = "notes",
        reconciliationStatus = "reconciled",
        campaignNames = listOf("campaign"),
        paymentReceiptStatus = "received",
        mergedSourceIds = listOf("M1"),
        feeEntries = listOf(RawOrderFeeEntry("fee", "rate", "chargedAmount", "roundUp", "0.015", "orderSource")),
    )

    /** 平台交來的費用項目，計算方式是 `fixedAmount` */
    private val rawFeeItem =
        RawFeeItem("fee", "fixedAmount", "foreignCardPayment", "roundDown", "0.5", appliesToNewOrders = true)

    /** 平台交來的訂單來源，含費用與接受的付款方式 */
    private val rawOrderSource = RawOrderSource(
        name = "source",
        fees = listOf(RawFeeValue("fee 1", "1")),
        acceptedPaymentMethods = listOf(RawAcceptedPaymentMethod("method", listOf(RawFeeValue("fee 2", "2")))),
    )

    /** 平台交來的開團，狀態是 `closed` */
    private val rawCampaign = RawCampaign("C1", "campaign", 1, 2, "closed", 3, "notes")

    /** 驗證 [RawOrder.toLedgerOrder] 的每個欄位都對應到領域型別的同一個欄位 */
    @Test
    fun toLedgerOrder_全部欄位_逐一對應() {
        // When
        val order = rawOrder.toLedgerOrder()

        // Then
        val expected = LedgerOrder(
            id = "A1",
            customer = LedgerCustomer("name", "N", CustomerTier.VIP),
            status = OrderStatus.PURCHASED,
            currency = CurrencyCode("JPY"),
            date = Instant.fromEpochMilliseconds(1_700_000_000_123),
            items = listOf(LedgerOrderItem("I1", "item", 3, "1.5".toBigDecimal())),
            itemCost = 2.toBigDecimal(),
            domesticShipping = 3.toBigDecimal(),
            internationalShipping = 4.toBigDecimal(),
            foreignDomesticShipping = 5.toBigDecimal(),
            chargedAmount = 6.toBigDecimal(),
            cardlessDeductionAmount = 7.toBigDecimal(),
            cardlessSupplementAmount = 8.toBigDecimal(),
            orderSource = "source",
            categories = listOf("category 2", "category 1"),
            paymentMethod = "method",
            notes = "notes",
            reconciliationStatus = "reconciled",
            campaignNames = listOf("campaign"),
            paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
            photos = emptyList(),
            mergedSourceIds = listOf("M1"),
            feeEntries = listOf(
                OrderFeeEntry(
                    name = "fee",
                    calculation = FeeCalculation.RATE,
                    rateBase = FeeRateBase.CHARGED_AMOUNT,
                    rounding = FeeRounding.ROUND_UP,
                    value = "0.015".toBigDecimal(),
                    origin = FeeEntryOrigin.ORDER_SOURCE,
                ),
            ),
        )
        assertEquals(expected, order.valueOrFail())
    }

    /** 驗證開團、費用項目、訂單來源、付款方式與行事曆提醒都逐一對應到領域型別 */
    @Test
    fun toDomain_開團與主檔_逐一對應() {
        assertEquals(
            Campaign(
                id = "C1",
                name = "campaign",
                openDate = Instant.fromEpochMilliseconds(1),
                closeDate = Instant.fromEpochMilliseconds(2),
                status = CampaignStatus.CLOSED,
                settledDate = Instant.fromEpochMilliseconds(3),
                notes = "notes",
            ),
            rawCampaign.toCampaign().valueOrFail(),
        )
        assertEquals(
            FeeItemInfo(
                name = "fee",
                calculation = FeeCalculation.FIXED_AMOUNT,
                rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
                rounding = FeeRounding.ROUND_DOWN,
                defaultValue = "0.5".toBigDecimal(),
                appliesToNewOrders = true,
            ),
            rawFeeItem.toFeeItemInfo().valueOrFail(),
        )
        assertEquals(
            OrderSourceInfo(
                name = "source",
                fees = listOf(FeeItemValue("fee 1", 1.toBigDecimal())),
                acceptedPaymentMethods =
                listOf(AcceptedPaymentMethod("method", listOf(FeeItemValue("fee 2", 2.toBigDecimal())))),
            ),
            rawOrderSource.toOrderSourceInfo().valueOrFail(),
        )
        assertEquals(
            PaymentMethodInfo("method", PaymentMethodFlags(isCardless = true, isBankTransfer = false)),
            RawPaymentMethod("method", isCardless = true, isBankTransfer = false).toPaymentMethodInfo(),
        )
        assertEquals(
            CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(5)),
            RawReminderLink("C1", "event", 5).toCampaignReminderLink(),
        )
    }

    /** 驗證轉成領域型別再轉回平台型別，得到原本的值 */
    @Test
    fun toRaw_由值型別轉出的領域型別_轉回原本的值() {
        // Given
        val rawPaymentMethod = RawPaymentMethod("method", isCardless = true, isBankTransfer = false)
        val rawReminderLink = RawReminderLink("C1", "event", 5)

        // When
        val order = rawOrder.toLedgerOrder().valueOrFail().toRawOrder()
        val campaign = rawCampaign.toCampaign().valueOrFail().toRawCampaign()
        val feeItem = rawFeeItem.toFeeItemInfo().valueOrFail().toRawFeeItem()
        val orderSource = rawOrderSource.toOrderSourceInfo().valueOrFail().toRawOrderSource()
        val paymentMethod = rawPaymentMethod.toPaymentMethodInfo().toRawPaymentMethod()
        val reminderLink = rawReminderLink.toCampaignReminderLink().toRawReminderLink()

        // Then
        assertEquals(rawOrder, order)
        assertEquals(rawCampaign, campaign)
        assertEquals(rawFeeItem, feeItem)
        assertEquals(rawOrderSource, orderSource)
        assertEquals(rawPaymentMethod, paymentMethod)
        assertEquals(rawReminderLink, reminderLink)
    }

    /** 驗證任何一個值讀不懂時，失敗原因是指出紀錄種類、編號或名稱，以及欄位的 [PersistenceFailure.DataCorruption] */
    @Test
    fun toDomain_值讀不懂_指出紀錄與欄位() {
        val feeEntry = rawOrder.feeEntries.single()
        fun orderWithFee(entry: RawOrderFeeEntry) = rawOrder.copy(feeEntries = listOf(entry)).toLedgerOrder()
        val methodWithBadFee = RawAcceptedPaymentMethod("method", listOf(RawFeeValue("fee", "x")))
        val conversions = mapOf(
            "LedgerOrder.customerTier" to rawOrder.copy(customerTier = "x").toLedgerOrder(),
            "LedgerOrder.status" to rawOrder.copy(status = "x").toLedgerOrder(),
            "LedgerOrder.paymentReceiptStatus" to rawOrder.copy(paymentReceiptStatus = "x").toLedgerOrder(),
            "LedgerOrder.items.unitPrice" to
                rawOrder.copy(items = rawOrder.items.map { it.copy(unitPrice = "x") }).toLedgerOrder(),
            "LedgerOrder.itemCost" to rawOrder.copy(itemCost = "x").toLedgerOrder(),
            "LedgerOrder.domesticShipping" to rawOrder.copy(domesticShipping = "x").toLedgerOrder(),
            "LedgerOrder.internationalShipping" to rawOrder.copy(internationalShipping = "x").toLedgerOrder(),
            "LedgerOrder.foreignDomesticShipping" to rawOrder.copy(foreignDomesticShipping = "x").toLedgerOrder(),
            "LedgerOrder.chargedAmount" to rawOrder.copy(chargedAmount = "x").toLedgerOrder(),
            "LedgerOrder.cardlessDeductionAmount" to rawOrder.copy(cardlessDeductionAmount = "x").toLedgerOrder(),
            "LedgerOrder.cardlessSupplementAmount" to rawOrder.copy(cardlessSupplementAmount = "x").toLedgerOrder(),
            "LedgerOrder.feeEntries.calculation" to orderWithFee(feeEntry.copy(calculation = "x")),
            "LedgerOrder.feeEntries.rateBase" to orderWithFee(feeEntry.copy(rateBase = "x")),
            "LedgerOrder.feeEntries.rounding" to orderWithFee(feeEntry.copy(rounding = "x")),
            "LedgerOrder.feeEntries.value" to orderWithFee(feeEntry.copy(value = "x")),
            "LedgerOrder.feeEntries.origin" to orderWithFee(feeEntry.copy(origin = "x")),
            "Campaign.status" to rawCampaign.copy(status = "x").toCampaign(),
            "FeeItem.calculation" to rawFeeItem.copy(calculation = "x").toFeeItemInfo(),
            "FeeItem.rateBase" to rawFeeItem.copy(rateBase = "x").toFeeItemInfo(),
            "FeeItem.rounding" to rawFeeItem.copy(rounding = "x").toFeeItemInfo(),
            "FeeItem.defaultValue" to rawFeeItem.copy(defaultValue = "x").toFeeItemInfo(),
            "OrderSource.fees.value" to
                rawOrderSource.copy(fees = listOf(RawFeeValue("fee", "x"))).toOrderSourceInfo(),
            "OrderSource.acceptedPaymentMethods.fees.value" to
                rawOrderSource.copy(acceptedPaymentMethods = listOf(methodWithBadFee)).toOrderSourceInfo(),
        )
        val identifiers =
            mapOf("LedgerOrder" to "A1", "Campaign" to "C1", "FeeItem" to "fee", "OrderSource" to "source")
        for ((expected, result) in conversions) {
            val entity = expected.substringBefore(".")
            assertEquals(
                PersistenceFailure.DataCorruption(entity, identifiers.getValue(entity), expected.substringAfter(".")),
                result.failureOrFail(),
            )
        }
    }
}
