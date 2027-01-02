package com.leoho.buyledger.platform

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.media.ExifInterface
import android.net.Uri
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.ui.orders.writePhoto
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import java.io.File
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試把挑選的照片縮小、轉成 JPEG 並寫進暫存目錄 */
class StagedPhotoWriterTest {

    /** 受測 App 的 context */
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    /** 測試的檔案 */
    private val root = File(context.cacheDir, "StagedPhotoWriterTest")

    /** 使用者挑選的照片 */
    private val picked = File(root, "picked")

    /** 暫存目錄 */
    private val staging = File(root, "staging")

    /** 產生過的識別碼數量 */
    private val idCount = AtomicInteger()

    /** 建立空的暫存目錄 */
    @BeforeTest
    fun setUp() {
        root.deleteRecursively()
        staging.mkdirs()
    }

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        root.deleteRecursively()
    }

    // spectra-scenario: android-app / Adding a large photo
    /** 驗證大照片縮成長邊 1600 的 JPEG，沒有留下寫到一半的檔案 */
    @Test
    fun stage_4000乘3000的照片_縮成長邊1600的JPEG() {
        // Given
        val photo = File(picked, "large.jpg").writePhoto(4_000, 3_000, Color.RED)

        // When
        val staged = stage(photo)

        // Then
        assertEquals(0, staged.failedCount)
        assertEquals(listOf("photo-1" to File(staging, "photo-1.jpg").path), staged.photos.map { it.id to it.path })
        assertEquals(Triple("image/jpeg", 1_600, 1_200), readSize("photo-1.jpg"))
        assertEquals(listOf("photo-1.jpg"), stagedNames)
    }

    /** 驗證直拍的照片依方向轉正，寬與高對調 */
    @Test
    fun stage_直拍的照片_轉正後再縮小() {
        // Given
        val photo = File(picked, "portrait.jpg").writePhoto(3_200, 2_400, Color.RED)
        ExifInterface(photo).run {
            setAttribute(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_ROTATE_90.toString())
            saveAttributes()
        }

        // When
        stage(photo)

        // Then
        assertEquals(Triple("image/jpeg", 1_200, 1_600), readSize("photo-1.jpg"))
    }

    /** 驗證比上限小的照片維持原本的大小，PNG 也轉成 JPEG */
    @Test
    fun stage_小的PNG_維持原本的大小並轉成JPEG() {
        // Given
        picked.mkdirs()
        val photo = File(picked, "small.png")
        val bitmap = Bitmap.createBitmap(40, 30, Bitmap.Config.ARGB_8888).apply { eraseColor(Color.BLUE) }
        photo.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }

        // When
        stage(photo)

        // Then
        assertEquals(Triple("image/jpeg", 40, 30), readSize("photo-1.jpg"))
    }

    /** 驗證 PNG 透明的部分是白色，半透明的部分和白色混合，和 iOS 相同 */
    @Test
    fun stage_透明背景的PNG_透明的部分填成白色() {
        // Given
        picked.mkdirs()
        val photo = File(picked, "transparent.png")
        // 左半邊完全透明，右半邊是半透明的紅色
        val bitmap = Bitmap.createBitmap(64, 32, Bitmap.Config.ARGB_8888)
        Canvas(bitmap).drawRect(Rect(32, 0, 64, 32), Paint().apply { color = Color.argb(128, 255, 0, 0) })
        photo.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }

        // When
        stage(photo)

        // Then
        val staged = BitmapFactory.decodeFile(File(staging, "photo-1.jpg").path)
        assertColor(Color.WHITE, staged.getPixel(8, 16))
        assertColor(Color.rgb(255, 127, 127), staged.getPixel(56, 16))
    }

    /** 驗證一張損壞、一張不在時計入失敗，其他張依挑選的順序寫好 */
    @Test
    fun stage_其中兩張讀不到_其他張依順序寫好並回報張數() {
        // Given
        val first = File(picked, "first.jpg").writePhoto(20, 10, Color.RED)
        val damaged = File(picked, "damaged.jpg").apply { writeText("不是照片") }
        val missing = File(picked, "missing.jpg")
        val last = File(picked, "last.jpg").writePhoto(10, 20, Color.BLUE)

        // When
        val staged = stage(first, damaged, missing, last)

        // Then
        assertEquals(2, staged.failedCount)
        assertEquals(
            listOf(Triple("image/jpeg", 20, 10), Triple("image/jpeg", 10, 20)),
            staged.photos.map { readSize(File(it.path).name) },
        )
        assertEquals(staged.photos.map { File(it.path).name }.sorted(), stagedNames)
    }

    // spectra-scenario: android-app / The form closes while a photo is imported
    /** 驗證寫好第一張之後取消，刪除這一批的全部檔案 */
    @Test
    fun stage_途中取消_刪除已經寫好的檔案() {
        // Given
        val photos = List(3) { File(picked, "$it.jpg").writePhoto(20, 10, Color.RED) }
        var stagedNamesBeforeCancel: List<String>? = null

        // When
        val isCancelled = runBlocking {
            val importing = async(Dispatchers.Default) {
                val importingContext = coroutineContext
                makeWriter {
                    // 開始寫第二張時表單關閉
                    if (idCount.get() == 1) {
                        stagedNamesBeforeCancel = stagedNames
                        importingContext.cancel()
                    }
                }.stage(photos.map { Uri.fromFile(it) })
            }
            importing.join()
            importing.isCancelled
        }

        // Then
        assertTrue(isCancelled)
        assertEquals(listOf("photo-1.jpg"), stagedNamesBeforeCancel)
        assertEquals(emptyList(), stagedNames)
    }

    /** 驗證只刪除暫存目錄裡的檔案，其他位置的檔案不動 */
    @Test
    fun discard_目錄外的檔案_只刪除暫存檔() {
        // Given
        val staged = File(staging, "photo.jpg").apply { writeText("暫存") }
        val stored = File(root, "stored").apply { writeText("已存") }
        val outside = File(staging, "../stored").path

        // When
        runBlocking { makeWriter().discard(listOf(staged.path, stored.path, outside)) }

        // Then
        assertEquals(emptyList(), stagedNames)
        assertTrue(stored.exists(), "刪除了暫存目錄以外的檔案")
    }

    /** 暫存目錄裡的檔名 */
    private val stagedNames: List<String>
        get() = staging.list().orEmpty().sorted()

    /**
     * 建立受測的物件，識別碼依序是 `photo-1`、`photo-2`
     *
     * @param onStart 每一張開始之前執行
     * @return 寫進測試暫存目錄的物件
     */
    private fun makeWriter(onStart: () -> Unit = {}): StagedPhotoWriter = StagedPhotoWriter(
        stagingDirectory = staging,
        contentResolver = context.contentResolver,
        makeId = {
            onStart()
            "photo-${idCount.incrementAndGet()}"
        },
        ioDispatcher = Dispatchers.IO,
    )

    /**
     * 依序匯入照片
     *
     * @param photos 使用者挑選的檔案
     * @return 匯入的結果
     */
    private fun stage(vararg photos: File): PhotoImportResult =
        runBlocking { makeWriter().stage(photos.map { Uri.fromFile(it) }) }

    /**
     * 讀取一張暫存照片的格式與大小
     *
     * @param name 暫存檔的檔名
     * @return 格式、寬與高
     */
    private fun readSize(name: String): Triple<String?, Int, Int> {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(File(staging, name).path, options)
        return Triple(options.outMimeType, options.outWidth, options.outHeight)
    }

    /**
     * 比對顏色；JPEG 壓縮後會有些微的差異
     *
     * @param expected 預期的顏色
     * @param actual 照片上的顏色
     */
    private fun assertColor(expected: Int, actual: Int) {
        val largestDifference = maxOf(
            abs(Color.red(expected) - Color.red(actual)),
            abs(Color.green(expected) - Color.green(actual)),
            abs(Color.blue(expected) - Color.blue(actual)),
        )
        assertTrue(
            largestDifference <= COLOR_TOLERANCE,
            "預期 #${expected.toHexString()}，實際 #${actual.toHexString()}",
        )
    }

    /** 比對的標準 */
    private companion object {

        /** 壓縮造成的差異上限，每個顏色的範圍是 0 到 255 */
        const val COLOR_TOLERANCE = 8
    }
}
