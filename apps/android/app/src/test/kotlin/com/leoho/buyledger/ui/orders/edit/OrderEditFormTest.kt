package com.leoho.buyledger.ui.orders.edit

import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditNumber
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試訂單表單由共用狀態算出的內容 */
class OrderEditFormTest {

    /** 有商品與費用的表單，全部數字都讀得懂 */
    private val form = sampleOrderEditEditor().form

    /** 讀不懂的數字，例如之後版本寫入的格式 */
    private val unreadable = OrderEditNumber(text = "abc", value = "abc")

    /** 驗證數字都讀得懂時可以儲存 */
    @Test
    fun hasUnreadableNumber_全部讀得懂_可以儲存() {
        // Then
        assertFalse(form.hasUnreadableNumber)
    }

    /** 驗證任何一個金額、商品或費用讀不懂時都不能儲存 */
    @Test
    fun hasUnreadableNumber_其中一個讀不懂_不能儲存() {
        // Given
        val item = form.items.first()
        val sourceFee = form.sourceFees.first()
        val otherFee = form.otherFees.first()
        val forms = mapOf(
            "商品成本" to form.copy(itemCost = unreadable),
            "國內運費" to form.copy(domesticShipping = unreadable),
            "國際運費" to form.copy(internationalShipping = unreadable),
            "境外運費" to form.copy(foreignDomesticShipping = unreadable),
            "客戶實付" to form.copy(chargedAmount = unreadable),
            "無卡折抵" to form.copy(cardlessDeductionAmount = unreadable),
            "無卡補款" to form.copy(cardlessSupplementAmount = unreadable),
            "商品數量" to form.copy(items = listOf(item.copy(quantity = unreadable))),
            "商品單價" to form.copy(items = listOf(item.copy(unitPrice = unreadable))),
            "來源費用" to form.copy(sourceFees = listOf(sourceFee.copy(value = unreadable))),
            "其他費用" to form.copy(otherFees = listOf(otherFee.copy(value = unreadable))),
        )

        // When
        val accepted = forms.filterValues { !it.hasUnreadableNumber }.keys

        // Then
        assertEquals(emptySet(), accepted)
    }

    /** 驗證已存的照片以雜湊讀取，新挑選的照片以暫存檔讀取 */
    @Test
    fun toReference_已存與新挑選的照片_各自的位置() {
        // When
        val references = listOf(
            OrderEditPhoto.Saved(id = "1", sha256 = "hash", byteCount = 10),
            OrderEditPhoto.Staged(id = "2", path = "/staging/2.jpg"),
        ).map { it.toReference() }

        // Then
        assertEquals(
            listOf(OrderPhotoReference.Saved("hash"), OrderPhotoReference.Staged("/staging/2.jpg")),
            references,
        )
    }
}
