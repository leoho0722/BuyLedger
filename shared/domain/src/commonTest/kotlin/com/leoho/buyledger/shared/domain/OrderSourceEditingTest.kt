package com.leoho.buyledger.shared.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 訂單來源引用的費用項目與付款方式改名、移除，以及兩個訂單來源合併 */
class OrderSourceEditingTest {

    /** 驗證沒有新名稱時只改名，位置與數值不變；一個付款方式有新名稱不影響另一個付款方式 */
    @Test
    fun renamingFeeItem_同一處沒有新名稱_改名且位置與數值不變() {
        // Given
        val examples = listOf(
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("運費", "2"), makeFeeValue("平台費", "5"))) to
                makeOrderSource("蝦皮", fees = listOf(makeFeeValue("運費", "2"), makeFeeValue("平台手續費", "5"))),
            makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(
                    accepted("信用卡", makeFeeValue("平台費", "1")),
                    accepted("蝦皮錢包", makeFeeValue("運費", "2"), makeFeeValue("平台費", "3")),
                ),
            ) to makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(
                    accepted("信用卡", makeFeeValue("平台手續費", "1")),
                    accepted("蝦皮錢包", makeFeeValue("運費", "2"), makeFeeValue("平台手續費", "3")),
                ),
            ),
            makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(
                    accepted("信用卡", makeFeeValue("平台費", "1")),
                    accepted("蝦皮錢包", makeFeeValue("平台手續費", "5")),
                ),
            ) to makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(
                    accepted("信用卡", makeFeeValue("平台手續費", "1")),
                    accepted("蝦皮錢包", makeFeeValue("平台手續費", "5")),
                ),
            ),
            makeOrderSource(
                "蝦皮",
                fees = listOf(makeFeeValue("運費", "2")),
                acceptedPaymentMethods = listOf(accepted("信用卡", makeFeeValue("包材費", "3"))),
            ).let { it to it },
        )

        // When
        val renamed = examples.map { (orderSource, _) -> orderSource.renamingFeeItem("平台費", "平台手續費") }

        // Then
        assertEquals(examples.map { (_, expected) -> expected }, renamed)
    }

    /** 驗證新名稱已在同一個清單，或在自身與付款方式的另一邊時，保留新名稱那一筆並移除舊名稱 */
    @Test
    fun renamingFeeItem_已有新名稱_保留新名稱的位置與數值() {
        // Given
        val oldFee = makeFeeValue("平台費", "1")
        val newFee = makeFeeValue("平台手續費", "5")
        val examples = listOf(
            makeOrderSource("蝦皮", fees = listOf(oldFee, newFee)) to makeOrderSource("蝦皮", fees = listOf(newFee)),
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("運費", "2"), newFee, oldFee)) to
                makeOrderSource("蝦皮", fees = listOf(makeFeeValue("運費", "2"), newFee)),
            makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡", oldFee, newFee))) to
                makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡", newFee))),
            makeOrderSource(
                "蝦皮",
                fees = listOf(oldFee),
                acceptedPaymentMethods = listOf(accepted("信用卡", newFee)),
            ) to makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡", newFee))),
            makeOrderSource(
                "蝦皮",
                fees = listOf(newFee),
                acceptedPaymentMethods = listOf(accepted("信用卡", oldFee)),
            ) to makeOrderSource(
                "蝦皮",
                fees = listOf(newFee),
                acceptedPaymentMethods = listOf(accepted("信用卡")),
            ),
        )

        // When
        val renamed = examples.map { (orderSource, _) -> orderSource.renamingFeeItem("平台費", "平台手續費") }

        // Then
        assertEquals(examples.map { (_, expected) -> expected }, renamed)
    }

    /** 驗證自身與每個付款方式的費用都移除，接受的付款方式保留 */
    @Test
    fun removingFeeItem_自身與付款方式都有_全部移除且付款方式保留() {
        // Given
        val orderSource = makeOrderSource(
            "蝦皮",
            fees = listOf(makeFeeValue("包材費", "30"), makeFeeValue("運費", "2")),
            acceptedPaymentMethods = listOf(
                accepted("信用卡", makeFeeValue("包材費", "10")),
                accepted("蝦皮錢包", makeFeeValue("金流手續費", "1"), makeFeeValue("包材費", "20")),
            ),
        )

        // When
        val removed = orderSource.removingFeeItem("包材費")

        // Then
        val expected = makeOrderSource(
            "蝦皮",
            fees = listOf(makeFeeValue("運費", "2")),
            acceptedPaymentMethods = listOf(accepted("信用卡"), accepted("蝦皮錢包", makeFeeValue("金流手續費", "1"))),
        )
        assertEquals(expected, removed)
    }

    /** 驗證沒有新名稱時原地改名，已有新名稱時不論先後都保留新名稱的費用 */
    @Test
    fun renamingPaymentMethod_有無新名稱_改名或移除舊名稱() {
        // Given
        val oldMethod = accepted("信用卡", makeFeeValue("金流手續費", "2"))
        val newMethod = accepted("刷卡", makeFeeValue("金流手續費", "9"))
        val wallet = accepted("蝦皮錢包", makeFeeValue("金流手續費", "1"))
        val examples = listOf(
            listOf(oldMethod, wallet) to listOf(accepted("刷卡", makeFeeValue("金流手續費", "2")), wallet),
            listOf(oldMethod, wallet, newMethod) to listOf(wallet, newMethod),
            listOf(newMethod, oldMethod) to listOf(newMethod),
            listOf(wallet) to listOf(wallet),
        )
        val fees = listOf(makeFeeValue("平台手續費", "5"))

        // When
        val renamed = examples.map { (acceptedPaymentMethods, _) ->
            makeOrderSource("蝦皮", fees, acceptedPaymentMethods).renamingPaymentMethod("信用卡", "刷卡")
        }

        // Then
        assertEquals(examples.map { (_, expected) -> makeOrderSource("蝦皮", fees, expected) }, renamed)
    }

    /** 驗證只移除指定的付款方式，自身的費用不變 */
    @Test
    fun removingPaymentMethod_接受多個付款方式_只移除指定的() {
        // Given
        val fees = listOf(makeFeeValue("平台手續費", "5"))
        val linePay = accepted("LINE Pay", makeFeeValue("金流手續費", "1"))
        val orderSource = makeOrderSource("官網", fees, listOf(linePay, accepted("信用卡")))

        // When
        val removed = orderSource.removingPaymentMethod("LINE Pay")

        // Then
        assertEquals(makeOrderSource("官網", fees, listOf(accepted("信用卡"))), removed)
    }

    /** 驗證衝突時以既有的為準，新增的接在後面，費用項目不會同時出現在自身與付款方式 */
    @Test
    fun merging_兩個訂單來源的設定_以既有的為準並補上沒有的() {
        // Given
        val platformFee = makeFeeValue("平台手續費", "5")
        val gatewayFee = makeFeeValue("金流手續費", "2")
        val packingFee = makeFeeValue("包材費", "10")
        val examples = listOf(
            Triple(
                makeOrderSource("蝦皮", listOf(platformFee), listOf(accepted("信用卡", gatewayFee))),
                makeOrderSource(
                    "蝦皮商城",
                    listOf(makeFeeValue("平台手續費", "6"), packingFee),
                    listOf(
                        accepted("蝦皮錢包", makeFeeValue("金流手續費", "1")),
                        accepted("信用卡", makeFeeValue("金流手續費", "3"), makeFeeValue("運費", "4")),
                    ),
                ),
                makeOrderSource(
                    "蝦皮",
                    listOf(platformFee, packingFee),
                    listOf(
                        accepted("信用卡", gatewayFee, makeFeeValue("運費", "4")),
                        accepted("蝦皮錢包", makeFeeValue("金流手續費", "1")),
                    ),
                ),
            ),
            Triple(
                makeOrderSource("蝦皮", listOf(platformFee), listOf(accepted("信用卡"))),
                makeOrderSource(
                    "蝦皮商城",
                    acceptedPaymentMethods = listOf(
                        accepted("信用卡", makeFeeValue("平台手續費", "1")),
                        accepted("蝦皮錢包", makeFeeValue("平台手續費", "1"), packingFee),
                    ),
                ),
                makeOrderSource(
                    "蝦皮",
                    listOf(platformFee),
                    listOf(accepted("信用卡"), accepted("蝦皮錢包", packingFee)),
                ),
            ),
            Triple(
                makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡", platformFee))),
                makeOrderSource("蝦皮商城", fees = listOf(makeFeeValue("平台手續費", "6"))),
                makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡", platformFee))),
            ),
            makeOrderSource("蝦皮", listOf(platformFee), listOf(accepted("信用卡"))).let { existing ->
                Triple(existing, makeOrderSource("蝦皮商城"), existing)
            },
        )

        // When
        val merged = examples.map { (existing, renamed, _) -> existing.merging(renamed) }

        // Then
        assertEquals(examples.map { (_, _, expected) -> expected }, merged)
    }

    /** 驗證引用的名稱只有寫法不同時，改名、移除與合併都視為同一個名稱 */
    @Test
    fun 所有改寫_引用的名稱是另一種寫法_視為同一個名稱() {
        // Given
        val fee = makeFeeValue(DECOMPOSED_NAME)
        val source = makeOrderSource("A", listOf(fee), listOf(accepted("信用卡", fee), accepted(DECOMPOSED_NAME)))
        val composed = makeFeeValue(COMPOSED_NAME, "9")

        // When
        val results = listOf(
            source.renamingFeeItem(COMPOSED_NAME, "new"),
            source.copy(fees = listOf(makeFeeValue("old"), fee)).renamingFeeItem("old", COMPOSED_NAME),
            source.removingFeeItem(COMPOSED_NAME),
            source.renamingPaymentMethod(COMPOSED_NAME, "new"),
            source.renamingPaymentMethod("信用卡", COMPOSED_NAME),
            source.removingPaymentMethod(COMPOSED_NAME),
            source.merging(makeOrderSource("B", listOf(composed), listOf(accepted(COMPOSED_NAME, composed)))),
            makeOrderSource("A", acceptedPaymentMethods = listOf(accepted(DECOMPOSED_NAME, fee)))
                .merging(makeOrderSource("B", listOf(composed), listOf(accepted(COMPOSED_NAME, composed)))),
        )

        // Then
        val newFee = makeFeeValue("new")
        val expected = listOf(
            source.copy(
                fees = listOf(newFee),
                acceptedPaymentMethods = listOf(accepted("信用卡", newFee), accepted(DECOMPOSED_NAME)),
            ),
            source,
            source.copy(
                fees = emptyList(),
                acceptedPaymentMethods = listOf(accepted("信用卡"), accepted(DECOMPOSED_NAME)),
            ),
            source.copy(acceptedPaymentMethods = listOf(accepted("信用卡", fee), accepted("new"))),
            source.copy(acceptedPaymentMethods = listOf(accepted(DECOMPOSED_NAME))),
            source.copy(acceptedPaymentMethods = listOf(accepted("信用卡", fee))),
            source,
            makeOrderSource("A", acceptedPaymentMethods = listOf(accepted(DECOMPOSED_NAME, fee))),
        )
        assertEquals(expected, results)
    }
}
