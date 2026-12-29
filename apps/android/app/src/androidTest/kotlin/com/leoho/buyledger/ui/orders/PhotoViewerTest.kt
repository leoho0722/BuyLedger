package com.leoho.buyledger.ui.orders

import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.unit.IntSize
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.hasPaneAncestor
import com.leoho.buyledger.ui.navigation.AppScreenKey
import org.junit.Rule
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue

/** 測試從訂單表單的縮圖打開照片檢視 */
class PhotoViewerTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "PhotoViewerTest")

    // spectra-scenario: order-photo-attachments / Tapping a thumbnail opens the viewer at that photo
    // spectra-scenario: order-photo-attachments / Swiping navigates between photos in stored order
    // spectra-scenario: order-photo-attachments / Closing the viewer preserves the draft
    // spectra-scenario: navigation-path-integrity / Photo viewing is the only modal above the form on Android
    // spectra-scenario: navigation-path-integrity / Unsaved change protection survives photo viewing
    // spectra-scenario: sheet-nested-presentation / Photo viewer opens as a full-screen modal on Android
    /** 驗證檢視是表單上唯一而且蓋滿視窗的視窗，由點的那一張開始、可以換頁，關閉後輸入還在，離開表單仍要確認 */
    @Test
    fun open_點第三張縮圖_從第三張開始而且可以換頁返回() {
        // Given
        val screen = app.launch(SeedProfile.PHOTOS)
        screen.openOrderForm(SeedFixtures.Orders.WITH_PHOTOS)
        composeRule.waitForThumbnails(screen, count = 5)
        screen.type(screen.notesLabel, "客人要禮盒")
        val windowBounds = screen.activity.windowManager.currentWindowMetrics.bounds

        // When
        composeRule.scrollToPhotos(screen)
        val windowsBeforeViewing = composeRule.countWindows()
        composeRule.thumbnails(screen)[2].performScrollTo().performClick()
        screen.waitForText("3/5")
        val windowsWhileViewing = composeRule.countWindows()
        val viewerSize = composeRule.onNode(isDialog()).fetchSemanticsNode().size
        val sheetNodes = composeRule.onAllNodes(hasPaneAncestor).fetchSemanticsNodes()
        composeRule.photoPager().performTouchInput { swipeLeft() }
        screen.waitForText("4/5")
        screen.clickDescription(screen.string(R.string.common_action_label_close))
        screen.waitUntilGone("4/5")
        val windowsAfterViewing = composeRule.countWindows()
        composeRule.waitForThumbnails(screen, count = 5)
        val keptNotes = screen.fieldText(screen.notesLabel)
        screen.closeForm()

        // Then
        assertEquals(listOf(1, 2, 1), listOf(windowsBeforeViewing, windowsWhileViewing, windowsAfterViewing))
        assertEquals(IntSize(windowBounds.width(), windowBounds.height()), viewerSize)
        assertTrue(sheetNodes.isEmpty(), "照片檢視是 sheet")
        assertEquals("客人要禮盒", keptNotes)
        screen.waitForText(R.string.orders_edit_message_order_has_unsaved)
    }

    // spectra-scenario: order-photo-attachments / Going back closes only the viewer on Android
    /** 驗證檢視開著時以系統返回只關閉檢視，表單仍開著而且備註與照片不變 */
    @Test
    fun goBack_改過草稿後開檢視_只關閉檢視而且草稿不變() {
        // Given
        val screen = app.launch(SeedProfile.PHOTOS)
        screen.openOrderForm(SeedFixtures.Orders.WITH_PHOTOS)
        composeRule.waitForThumbnails(screen, count = 5)
        screen.type(screen.notesLabel, "客人要禮盒")
        composeRule.scrollToPhotos(screen)
        composeRule.thumbnails(screen)[1].performScrollTo().performClick()
        screen.waitForText("2/5")
        // 鍵盤開著時，返回鍵只會收起鍵盤
        screen.waitUntil { !screen.isKeyboardShown() }

        // When
        screen.goBack()
        screen.waitUntilGone("2/5")

        // Then
        assertEquals("客人要禮盒", screen.fieldText(screen.notesLabel))
        composeRule.waitForThumbnails(screen, count = 5)
        assertIs<AppScreenKey.OrderForm>(screen.topScreen)
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_message_order_has_unsaved)))
    }

    /** 驗證換頁之後鎖定 App，解鎖後停在同一張，而不是打開檢視時的那一張 */
    @Test
    fun lock_換到另一張後鎖定_解鎖後頁碼不變() {
        // Given
        val gate = TestGate()
        val screen = app.launch(
            SeedProfile.PHOTOS,
            preferences = mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true),
            biometric = FakeBiometricAuthenticator(gate = gate),
        )
        screen.openOrderForm(SeedFixtures.Orders.WITH_PHOTOS)
        composeRule.waitForThumbnails(screen, count = 5)
        composeRule.scrollToPhotos(screen)
        composeRule.thumbnails(screen)[1].performScrollTo().performClick()
        screen.waitForText("2/5")
        composeRule.photoPager().performTouchInput { swipeLeft() }
        screen.waitForText("3/5")

        // When
        app.lockAndUnlock(gate)

        // Then
        screen.waitForDescription(screen.string(R.string.common_action_label_close))
        composeRule.waitForIdle()
        assertTrue(screen.isShown("3/5"), "解鎖後的頁碼改變：${screen.texts}")
    }

    // spectra-scenario: order-photo-attachments / Viewing a missing photo
    /** 驗證檔案不在的照片也能打開，說明原因；返回鍵只關閉檢視，而且只看照片不算修改，關閉表單時不詢問 */
    @Test
    fun open_檔案不在的照片_說明原因而且返回後仍在表單() {
        // Given
        val orderId = SeedFixtures.Orders.MINIMAL_TODAY
        val unavailableId = R.string.common_ui_label_photo_unavailable
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.addPhotosElsewhere(app, orderId, count = 2)
        val missing = assertIs<OrderEditPhoto.Saved>(
            screen
                .readOrder(app.process, orderId)
                .photos.photos
                .last(),
        )
        assertTrue(File(app.installation.paths.photosDirectory, missing.sha256).delete())
        screen.openOrderForm(orderId)
        composeRule.waitForThumbnails(screen, count = 1, descriptionId = unavailableId)

        // When
        composeRule.scrollToPhotos(screen)
        composeRule.thumbnails(screen, unavailableId)[0].performScrollTo().performClick()

        // Then
        screen.waitForText("2/2")
        screen.waitForText(unavailableId)
        screen.goBack()
        screen.waitUntilGone("2/2")
        assertTrue(screen.isDescribed(screen.customerNameLabel))
        screen.closeForm()
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_message_order_has_unsaved)), "只看照片卻詢問")
        screen.waitUntilFormClosed()
    }
}
