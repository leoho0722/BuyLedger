package com.leoho.buyledger.ui.orders

import android.os.Bundle
import androidx.compose.runtime.State
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditAmountField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.ui.format.formatTwd
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 App 在背景時行程被終止，回來之後訂單表單的輸入與照片 */
class OrderEditRestoreTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditRestoreTest")

    /** 代替系統的照片挑選器 */
    @get:Rule(order = 2)
    val picker = PhotoPickerRule()

    // spectra-scenario: android-app / Returning to an order being edited
    /** 驗證還沒儲存的備註與照片在行程終止後都還在，而且可以儲存 */
    @Test
    fun simulateProcessDeath_編輯時輸入備註並加入照片_都還在而且可以儲存() {
        // Given
        val orderId = SeedFixtures.Orders.MINIMAL_TODAY
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 1)
        screen.openOrderForm(orderId)
        screen.type(screen.notesLabel, "客人要禮盒")
        screen.tapAddPhotos()
        composeRule.waitForThumbnails(screen, count = 1)

        // When
        app.simulateProcessDeath()
        screen.waitForDescription(screen.customerNameLabel)
        val notes = screen.fieldText(screen.notesLabel)
        composeRule.waitForThumbnails(screen, count = 1)
        screen.saveForm()

        // Then
        assertEquals("客人要禮盒", notes)
        val saved = screen.readOrder(app.process, orderId)
        assertEquals("客人要禮盒" to 1, saved.form.notes to saved.photos.photos.size)
    }

    /** 驗證挑選照片時行程終止，回來之後選好的照片與之前的輸入都在表單，挑選器沒有再開一次 */
    @Test
    fun simulateProcessDeath_挑選器開著時行程終止_選好的照片加入表單() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 2)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.type(screen.notesLabel, "客人要禮盒")
        screen.holdPhotoPicker(picker)

        // When
        app.simulateProcessDeath()
        // 系統在 Activity 重建之後就送回結果，不等帳本與表單讀好
        picker.finish(screen)

        // Then
        composeRule.waitForThumbnails(screen, count = 2)
        assertEquals("客人要禮盒", screen.fieldText(screen.notesLabel))
        assertEquals(1, picker.maximumCounts.size)
    }

    /** 驗證新增訂單輸入到一半時行程終止，回來之後欄位都還在 */
    @Test
    fun simulateProcessDeath_新增訂單輸入到一半_欄位都還在() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小明")
        screen.selectSource(SeedFixtures.Lookups.COMMUNITY)
        screen.type(screen.chargedAmountLabel, "1200")

        // When
        app.simulateProcessDeath()
        screen.waitForDescription(screen.customerNameLabel)

        // Then
        assertEquals("王小明", screen.fieldText(screen.customerNameLabel))
        assertEquals("1200", screen.fieldText(screen.chargedAmountLabel).filter(Char::isDigit))
        assertTrue(screen.texts.any { SeedFixtures.Lookups.COMMUNITY in it }, "沒有還原訂單來源")
    }

    // spectra-scenario: android-app / The order was changed after the draft was stored
    /** 驗證行程終止前訂單已在別處更新時，還原的表單儲存後不覆寫，列出不同的實付金額 */
    @Test
    fun simulateProcessDeath_重建前訂單在別處更新_儲存時顯示衝突() {
        // Given
        val orderId = SeedFixtures.Orders.MINIMAL_TODAY
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(orderId)
        screen.type(screen.notesLabel, "客人要禮盒")
        val change = OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "3500")
        screen.changeOrderElsewhere(app.process, orderId, change)

        // When
        app.simulateProcessDeath()
        screen.waitForDescription(screen.customerNameLabel)
        val restoredNotes = screen.fieldText(screen.notesLabel)
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitForText(R.string.orders_edit_title_conflict)
        val expected = listOf(screen.chargedAmountLabel, formatTwd("3500", screen.locale))
        assertEquals(expected, expected.filter { it in screen.texts })
        assertEquals("客人要禮盒", restoredNotes)
        val saved = screen.readOrder(app.process, orderId).form
        assertEquals("" to "3500", saved.notes to saved.chargedAmount.value)
    }

    // spectra-scenario: android-app / A staged photo is gone
    /** 驗證其中一張暫存照片不在時保留另一張，並說明少了一張 */
    @Test
    fun simulateProcessDeath_其中一張暫存照片不在_保留另一張並說明() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 2)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.tapAddPhotos()
        composeRule.waitForThumbnails(screen, count = 2)
        assertTrue(
            app.installation.stagedFiles
                .first()
                .delete(),
        )

        // When
        app.simulateProcessDeath()
        screen.waitForDescription(screen.customerNameLabel)

        // Then
        composeRule.waitForThumbnails(screen, count = 1)
        screen.waitForText(screen.photoNotice(R.plurals.orders_edit_message_photos_unavailable_notice, count = 1))
    }

    /** 驗證選日期時行程終止而且草稿讀不懂，只說明沒有還原；看過說明之後，選日期的畫面不會自己打開 */
    @Test
    fun simulateProcessDeath_選日期時終止而且草稿讀不懂_只說明沒有還原() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        val notice = screen.string(R.string.orders_edit_draft_not_restored_title)
        val done = screen.string(R.string.common_action_button_done)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.scrollAndClick(screen.string(R.string.orders_edit_label_order_date))
        screen.waitForText(done)
        var replacedCount = 0

        // When
        app.simulateProcessDeath(editSavedState = { replacedCount = replaceDrafts(it) })
        screen.waitForText(notice)
        // 表單讀好之後才會顯示選日期的畫面
        screen.waitForDescription(screen.customerNameLabel)
        val isPickingDateBehindNotice = screen.isShown(done)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(notice)

        // Then
        assertEquals(1, replacedCount)
        assertFalse(isPickingDateBehindNotice)
        assertFalse(screen.isShown(done))
    }

    /**
     * 把保存的訂單草稿換成讀不懂的內容
     *
     * @param value 系統保存的畫面狀態，或其中的一部分
     * @return 換掉的份數
     */
    private fun replaceDrafts(value: Any?): Int = when (value) {
        is Bundle -> value.keySet().toList().sumOf { key ->
            @Suppress("DEPRECATION")
            val child = value.get(key)
            if (key == "draft" && child is String) {
                value.putString(key, "{}")
                1
            } else {
                replaceDrafts(child)
            }
        }

        is Map<*, *> -> value.values.sumOf(::replaceDrafts)

        is Iterable<*> -> value.sumOf(::replaceDrafts)

        is State<*> -> replaceDrafts(value.value)

        else -> 0
    }
}
