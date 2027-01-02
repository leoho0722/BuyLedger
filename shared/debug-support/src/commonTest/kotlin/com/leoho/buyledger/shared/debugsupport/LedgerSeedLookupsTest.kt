package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlin.time.Instant

/** 每個種子組合的主檔的測試 */
class LedgerSeedLookupsTest {

    /** 測試使用的基準時間 */
    private val referenceTime = Instant.parse("2026-04-30T15:30:00Z")

    // spectra-scenario: ui-test-launch-harness / Seeded master data names are user data
    /** 驗證主檔與訂單引用的名稱都是使用者會輸入的文字，不是字串目錄的鍵 */
    @Test
    fun makeLedgerSeed_每個組合_名稱不是字串目錄的鍵() {
        // Given
        val stringKey = Regex("[a-z]+(\\.[a-z][a-zA-Z0-9]*){2,3}")

        for (profile in SeedProfile.entries) {
            // When
            val seed = makeLedgerSeed(profile, referenceTime)

            // Then
            val lookups = seed.lookups
            val lookupNames = lookups.categories + lookups.reconciliationStatuses +
                lookups.paymentMethods.map { it.name } + lookups.orderSources.map { it.name } +
                lookups.feeItems.map { it.name }
            val sourceReferences = lookups.orderSources.flatMap { source ->
                source.acceptedPaymentMethods.map { it.paymentMethodName } + source.fees.map { it.feeItemName } +
                    source.acceptedPaymentMethods.flatMap { method -> method.fees.map { it.feeItemName } }
            }
            val orderReferences = seed.orders.flatMap { order ->
                order.categories + order.orderSource + order.paymentMethod + order.reconciliationStatus +
                    order.feeEntries.map { it.name }
            }
            val keys = (lookupNames + sourceReferences + orderReferences).filter(stringKey::matches)
            assertEquals(emptyList(), keys, "$profile 的名稱")
        }
    }

    // spectra-scenario: ui-test-launch-harness / Seeded master data names are user data / payment method names seeded with master data
    /** 驗證基本主檔的付款方式名稱與分類 */
    @Test
    fun makeLedgerSeed_只有主檔_付款方式的名稱與分類固定() {
        // Given
        val plain = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
        val expected = mapOf(
            "信用卡" to plain,
            "銀行轉帳" to PaymentMethodFlags(isCardless = false, isBankTransfer = true),
            "無卡" to PaymentMethodFlags(isCardless = true, isBankTransfer = false),
            "貨到付款" to plain,
            "LINE Pay" to plain,
            "Apple Pay" to plain,
        )

        // When
        val lookups = makeLedgerSeed(SeedProfile.LOOKUPS_ONLY, referenceTime).lookups

        // Then
        assertEquals(expected, lookups.paymentMethods.associate { it.name to it.flags })
    }

    // spectra-scenario: ui-test-launch-harness / Populated profile seeds fee configuration
    /** 驗證有主檔的組合都有自動帶入新訂單的費用項目，以及自己和付款方式都有費用的訂單來源 */
    @Test
    fun makeLedgerSeed_有主檔的組合_選了來源與付款方式會帶入費用() {
        for (profile in SeedProfile.entries - SeedProfile.EMPTY) {
            // When
            val lookups = makeLedgerSeed(profile, referenceTime).lookups

            // Then
            assertTrue(lookups.feeItems.any { it.appliesToNewOrders }, "$profile 的費用項目")
            assertTrue(
                lookups.orderSources.any { source ->
                    source.fees.isNotEmpty() && source.acceptedPaymentMethods.any { it.fees.isNotEmpty() }
                },
                "$profile 的訂單來源",
            )
        }
    }

    /** 驗證訂單來源設定引用的付款方式與費用項目都在主檔，編輯表單才選得到 */
    @Test
    fun makeLedgerSeed_每個組合_訂單來源引用的名稱都存在() {
        for (profile in SeedProfile.entries) {
            // When
            val lookups = makeLedgerSeed(profile, referenceTime).lookups

            // Then
            val methods = lookups.orderSources.flatMap { it.acceptedPaymentMethods }
            val feeNames = (lookups.orderSources.flatMap { it.fees } + methods.flatMap { it.fees })
                .map { it.feeItemName }
            assertTrue(
                lookups.paymentMethods.map { it.name }.containsAll(methods.map { it.paymentMethodName }),
                "$profile 的付款方式",
            )
            assertTrue(lookups.feeItems.map { it.name }.containsAll(feeNames), "$profile 的費用項目")
        }
    }
}
