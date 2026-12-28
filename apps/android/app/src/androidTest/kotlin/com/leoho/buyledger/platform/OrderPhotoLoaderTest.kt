package com.leoho.buyledger.platform

import android.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.testing.sha256
import com.leoho.buyledger.ui.orders.writePhoto
import java.io.File
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking

/** 測試讀取訂單照片：核對內容、縮小到需要的大小，讀不到時沒有照片 */
class OrderPhotoLoaderTest {

    /** 測試的檔案 */
    private val root = File(InstrumentationRegistry.getInstrumentation().targetContext.cacheDir, "OrderPhotoLoaderTest")

    /** 已存照片的目錄 */
    private val photosDirectory = File(root, "photos")

    /** 受測的物件 */
    private val loader = OrderPhotoLoader(photosDirectory, Dispatchers.IO)

    /** 刪除上一次中斷時留下的檔案 */
    @BeforeTest
    fun setUp() {
        root.deleteRecursively()
        photosDirectory.mkdirs()
    }

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        root.deleteRecursively()
    }

    /** 驗證已存的照片縮小到指定的長邊，長寬比不變 */
    @Test
    fun load_已存的照片比需要的大_縮小到指定的長邊() {
        // Given
        val photo = storePhoto(width = 400, height = 300)

        // When
        val image = load(photo, maxPixelSize = 100)

        // Then
        assertEquals(100 to 75, image?.size)
    }

    /** 驗證比需要的小的照片不放大 */
    @Test
    fun load_已存的照片比需要的小_維持原本的大小() {
        // Given
        val photo = storePhoto(width = 40, height = 30)

        // When
        val image = load(photo, maxPixelSize = 100)

        // Then
        assertEquals(40 to 30, image?.size)
    }

    /** 驗證還沒儲存的照片由暫存檔讀取 */
    @Test
    fun load_暫存的照片_由檔案的位置讀取() {
        // Given
        val file = File(root, "staging/photo.jpg").writePhoto(400, 200, Color.RED)

        // When
        val image = load(OrderPhotoReference.Staged(file.path), maxPixelSize = 200)

        // Then
        assertEquals(200 to 100, image?.size)
    }

    /** 驗證檔案不在、內容和雜湊不符或不能解碼時沒有照片 */
    @Test
    fun load_不在內容不符或不能解碼_沒有照片() {
        // Given
        val replaced = storePhoto(width = 40, height = 30)
        File(photosDirectory, replaced.sha256).writePhoto(40, 30, Color.BLUE)
        val textFile = File(root, "text").apply { writeText("不是照片") }
        val undecodable = textFile.sha256()
        textFile.renameTo(File(photosDirectory, undecodable))
        val references = listOf(
            OrderPhotoReference.Saved("0".repeat(64)),
            replaced,
            OrderPhotoReference.Saved(undecodable),
            OrderPhotoReference.Staged(File(root, "missing.jpg").path),
        )

        // When
        val images = references.map { load(it, maxPixelSize = 100) }

        // Then
        images.forEachIndexed { index, image -> assertNull(image, "第 $index 個不應該有照片") }
    }

    /** 照片的寬與高 */
    private val ImageBitmap.size: Pair<Int, Int>
        get() = width to height

    /**
     * 把一張照片放進已存照片的目錄
     *
     * @param width 寬度
     * @param height 高度
     * @return 照片的雜湊
     */
    private fun storePhoto(width: Int, height: Int): OrderPhotoReference.Saved {
        val file = File(root, "new.jpg").writePhoto(width, height, Color.RED)
        val sha256 = file.sha256()
        file.renameTo(File(photosDirectory, sha256))
        return OrderPhotoReference.Saved(sha256)
    }

    /**
     * 讀取一張照片
     *
     * @param photo 要讀的照片
     * @param maxPixelSize 最長邊的像素上限
     * @return 讀到的照片
     */
    private fun load(photo: OrderPhotoReference, maxPixelSize: Int): ImageBitmap? =
        runBlocking { loader.load(photo, maxPixelSize) }
}
