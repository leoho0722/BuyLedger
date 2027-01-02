package com.leoho.buyledger.ui.orders

import android.graphics.BitmapFactory
import android.graphics.Color
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import org.junit.Rule
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單表單的照片：加入的順序、張數上限、挑選時旋轉與連點、捨棄之後的暫存檔與檔案不在的照片 */
class OrderEditPhotosTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditPhotosTest")

    /** 代替系統的照片挑選器 */
    @get:Rule(order = 2)
    val picker = PhotoPickerRule()

    // spectra-scenario: android-app / Adding a large photo
    // spectra-scenario: order-photo-attachments / Oversized photo is downscaled
    /** 驗證儲存後的照片是長邊 1600 的 JPEG，而且沒有留下暫存檔 */
    @Test
    fun addPhotos_長邊4000的照片並儲存_存成長邊1600的JPEG() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = listOf(
            File(app.installation.directories.files, "picked/large.jpg").writePhoto(4_000, 3_000, Color.RED),
        )
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.tapAddPhotos()
        composeRule.waitForThumbnails(screen, count = 1)
        screen.saveForm()

        // Then
        val stored = app.installation.storedPhotoFiles.single()
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(stored.path, size)
        assertEquals(Triple("image/jpeg", 1_600, 1_200), Triple(size.outMimeType, size.outWidth, size.outHeight))
        assertEquals(emptyList(), app.installation.stagedFiles)
    }

    // spectra-scenario: order-photo-attachments / Adding photos within capacity
    /** 驗證沒有照片時一次最多可以選五張，選的三張依挑選器回傳的順序加入並儲存；照片挑選器依選取的順序回傳 */
    @Test
    fun addPhotos_沒有照片時選三張_依選取順序加入() {
        // Given
        val orderId = SeedFixtures.Orders.MINIMAL_TODAY
        val colors = listOf(Color.GREEN, Color.RED, Color.BLUE)
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = colors.mapIndexed { index, color ->
            File(app.installation.directories.files, "picked/$index.jpg").writePhoto(16, 16, color)
        }
        screen.openOrderForm(orderId)

        // When
        screen.tapAddPhotos()
        composeRule.waitForThumbnails(screen, count = 3)
        screen.saveForm()

        // Then
        val storedColors = screen.readOrder(app.process, orderId).photos.photos.hashes.map { hash ->
            File(app.installation.paths.photosDirectory, hash).readPhotoColor(colors)
        }
        assertEquals(if (picker.isPhotoPickerAvailable) colors else colors.asReversed(), storedColors)
        assertEquals(listOf(picker.expectedMaximum(5)), picker.maximumCounts.toList())
    }

    /** 驗證選了超過上限的張數時只加入五張，其他的暫存檔被刪除；沒有照片挑選器的裝置不能限制張數 */
    @Test
    fun addPhotos_選了超過上限的張數_只加入五張() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 7)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.tapAddPhotos()

        // Then
        composeRule.waitForThumbnails(screen, count = 5)
        screen.waitUntil { app.installation.stagedFiles.size == 5 }
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_label_add_photos)))
    }

    /** 驗證挑選照片時旋轉，選好的照片仍然加入表單，挑選器沒有再開一次 */
    @Test
    fun addPhotos_挑選器開著時旋轉_選好的照片加入表單() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 2)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.holdPhotoPicker(picker)

        // When
        screen.rotate()
        picker.finish(screen)

        // Then
        composeRule.waitForThumbnails(screen, count = 2)
        assertEquals(1, picker.maximumCounts.size)
    }

    /** 驗證挑選器還沒有回傳時，再點一次與旋轉後再點都不會開啟第二個；選好或取消之後可以再開啟 */
    @Test
    fun addPhotos_挑選器開著時再點加入照片_只開啟一次() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 2)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.holdPhotoPicker(picker)
        screen.tapAddPhotos()
        screen.rotate()
        screen.tapAddPhotos()
        val openedWhileWaiting = picker.maximumCounts.toList()
        picker.finish(screen)
        composeRule.waitForThumbnails(screen, count = 2)
        picker.pickedFiles = emptyList()
        screen.holdPhotoPicker(picker)
        picker.finish(screen)
        screen.holdPhotoPicker(picker)

        // Then
        assertEquals(listOf(5).map(picker::expectedMaximum), openedWhileWaiting)
        assertEquals(listOf(5, 3, 3).map(picker::expectedMaximum), picker.maximumCounts.toList())
    }

    /** 驗證裝置開不了挑選器時沒有加入照片，之後可以開啟時仍能再試 */
    @Test
    fun addPhotos_挑選器開啟失敗_之後可以再開啟() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 1)
        picker.isUnavailable = true
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.tapAddPhotos()
        picker.isUnavailable = false
        screen.tapAddPhotos()

        // Then
        composeRule.waitForThumbnails(screen, count = 1)
        assertEquals(1, picker.maximumCounts.size)
    }

    // spectra-scenario: android-app / Four photos are already attached
    /** 驗證已經有四張時只能再選一張，加入後不能再加 */
    @Test
    fun addPhotos_已經有四張_只能再選一張() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 1)
        screen.addPhotosElsewhere(app, SeedFixtures.Orders.MINIMAL_TODAY, count = 4, firstIndex = 1)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        composeRule.waitForThumbnails(screen, count = 4)

        // When
        screen.tapAddPhotos()

        // Then
        composeRule.waitForThumbnails(screen, count = 5)
        assertEquals(listOf(1), picker.maximumCounts.toList())
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_label_add_photos)))
    }

    /** 驗證其中一張不能解碼時加入其他張，並說明沒有加入的張數 */
    @Test
    fun addPhotos_其中一張損壞_加入其他張並說明張數() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        val damaged = File(app.installation.directories.files, "damaged.jpg").apply { writeText("不是照片") }
        picker.pickedFiles = listOf(damaged) + app.installation.makePickablePhotos(count = 2)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.tapAddPhotos()

        // Then
        composeRule.waitForThumbnails(screen, count = 2)
        screen.waitForText(screen.photoNotice(R.plurals.orders_edit_message_photo_import_failed_notice, count = 1))
    }

    // spectra-scenario: android-app / Discarding an order form with a new photo
    /** 驗證加入照片後捨棄修改，暫存檔被刪除，訂單沒有照片 */
    @Test
    fun discard_加入照片後捨棄_暫存檔被刪除() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        picker.pickedFiles = app.installation.makePickablePhotos(count = 2)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.tapAddPhotos()
        composeRule.waitForThumbnails(screen, count = 2)
        val stagedCount = app.installation.stagedFiles.size

        // When
        screen.cancelForm()
        screen.waitForText(R.string.orders_edit_message_order_has_unsaved)
        screen.click(screen.string(R.string.orders_list_label_discard_changes))
        screen.waitUntilFormClosed()

        // Then
        assertEquals(2, stagedCount)
        screen.waitUntil { app.installation.stagedFiles.isEmpty() }
        assertEquals(emptyList(), app.installation.storedPhotoFiles)
    }

    // spectra-scenario: android-app / Opening an order whose photo files are missing
    // spectra-scenario: order-photo-attachments / Opening the edit form of an order with a missing photo
    /** 驗證照片的檔案都不在時顯示佔位圖，仍然可以儲存備註，照片的紀錄不變 */
    @Test
    fun save_照片的檔案都不在_可以儲存備註而且保留照片的紀錄() {
        // Given
        val orderId = SeedFixtures.Orders.MINIMAL_TODAY
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.addPhotosElsewhere(app, orderId, count = 2)
        val photos = screen.readOrder(app.process, orderId).photos.photos
        app.installation.storedPhotoFiles.forEach { assertTrue(it.delete()) }
        screen.openOrderForm(orderId)
        composeRule.waitForThumbnails(screen, count = 2, descriptionId = R.string.common_ui_label_photo_unavailable)

        // When
        screen.type(screen.notesLabel, "客人要禮盒")
        screen.saveForm()

        // Then
        val saved = screen.readOrder(app.process, orderId)
        assertEquals("客人要禮盒", saved.form.notes)
        assertEquals(photos.hashes, saved.photos.photos.hashes)
        assertEquals(2, photos.size)
    }

    // spectra-scenario: order-photo-attachments / Deleting a missing photo while editing
    // spectra-scenario: order-photo-attachments / Delete control does not open the viewer
    /** 驗證可以刪除檔案不在的照片，不會打開檢視，儲存後只剩另一張 */
    @Test
    fun deletePhoto_檔案不在的照片_儲存後只剩另一張() {
        // Given
        val orderId = SeedFixtures.Orders.MINIMAL_TODAY
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.addPhotosElsewhere(app, orderId, count = 2)
        val (kept, missing) = screen
            .readOrder(app.process, orderId)
            .photos.photos.hashes
        assertTrue(File(app.installation.paths.photosDirectory, missing).delete())
        screen.openOrderForm(orderId)
        composeRule.waitForThumbnails(screen, count = 1, descriptionId = R.string.common_ui_label_photo_unavailable)

        // When
        composeRule.deletePhoto(screen, index = 1)
        val isViewerOpen = screen.isShown("2/2")
        screen.saveForm()

        // Then
        assertFalse(isViewerOpen, "刪除照片時打開了檢視")
        assertEquals(
            listOf(kept),
            screen
                .readOrder(app.process, orderId)
                .photos.photos.hashes,
        )
    }

    /** 每一張已存照片的雜湊，依顯示的順序 */
    private val List<OrderEditPhoto>.hashes: List<String>
        get() = map { (it as OrderEditPhoto.Saved).sha256 }
}
