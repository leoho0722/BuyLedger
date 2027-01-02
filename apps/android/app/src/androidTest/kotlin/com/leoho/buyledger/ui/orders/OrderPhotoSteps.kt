package com.leoho.buyledger.ui.orders

import android.app.Activity
import android.app.Instrumentation
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.net.Uri
import android.provider.MediaStore
import androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia
import androidx.annotation.ColorInt
import androidx.annotation.PluralsRes
import androidx.annotation.StringRes
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.SemanticsNodeInteractionCollection
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.finishPendingRequest
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderPickedPhoto
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestInstallation
import org.junit.rules.ExternalResource
import java.io.File
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.math.abs

/*
 * 訂單照片的測試共用的檔案、挑選器與步驟
 */

/** 等待照片的上限 */
private const val PHOTO_TIMEOUT_MILLIS = 10_000L

/** 一筆訂單的照片上限，出現在照片區段的說明 */
private const val MAXIMUM_PHOTO_COUNT = 5

/** 測試照片的邊長，不需要縮小 */
private const val SMALL_PHOTO_SIZE = 16

/** 每一張測試照片的顏色都不同，內容才不會相同 */
private const val COLOR_STEP = 0x0A1B2C

/** 不透明的黑色，測試照片的顏色由它開始 */
private const val OPAQUE_BLACK = 0xFF000000.toInt()

/** 文件選擇器不能限制張數 */
private const val UNLIMITED = Int.MAX_VALUE

/** 只挑選照片時 intent 的內容類型 */
private const val PHOTO_TYPE = "image/*"

/** 暫存照片的檔案 */
internal val TestInstallation.stagedFiles: List<File>
    get() = File(paths.toStorageLocation().photoStagingDirectory).listFiles().orEmpty().sortedBy { it.name }

/** 已經存進帳本的照片檔案 */
internal val TestInstallation.storedPhotoFiles: List<File>
    get() = paths.photosDirectory
        .listFiles { file -> file.isFile }
        .orEmpty()
        .sortedBy { it.name }

/** 開啟照片挑選器的每一種 intent：系統的挑選器、較舊的系統以 App 提供的替代品，以及文件選擇器 */
private val photoPickerFilter = IntentFilter().apply {
    addAction(MediaStore.ACTION_PICK_IMAGES)
    addAction(PickVisualMedia.ACTION_SYSTEM_FALLBACK_PICK_IMAGES)
    addAction(Intent.ACTION_OPEN_DOCUMENT)
    addDataType(PHOTO_TYPE)
}

/**
 * 代替系統的照片挑選器，不會真的開啟畫面；預設立刻回傳 [pickedFiles]
 *
 * 沒有要求依選取順序回傳時故意倒過來，因為系統這時不保證順序
 */
class PhotoPickerRule : ExternalResource() {

    /** 使用者會選的照片，依選取的順序；空的代表取消 */
    @Volatile
    var pickedFiles: List<File> = emptyList()

    /** 是否停在挑選的畫面，由 [finish] 決定什麼時候回傳；受測的 Activity 一直在前景 */
    @Volatile
    var isHeld = false

    /** 裝置是否沒有可以挑選照片的 App，開啟時會失敗 */
    @Volatile
    var isUnavailable = false

    /** 每次成功開啟時最多可以選的張數；文件選擇器選多張時沒有上限 */
    val maximumCounts = CopyOnWriteArrayList<Int>()

    /** 裝置有沒有照片挑選器；沒有時以文件選擇器代替，它不能限制張數，也不依選取的順序回傳 */
    val isPhotoPickerAvailable: Boolean =
        PickVisualMedia.isPhotoPickerAvailable(InstrumentationRegistry.getInstrumentation().targetContext)

    /** 停住時等待回傳的結果 */
    @Volatile
    private var heldResult: Instrumentation.ActivityResult? = null

    /** 記下每次開啟挑選器，沒有停住時立刻回傳 */
    private val monitor = object : Instrumentation.ActivityMonitor() {

        /**
         * 攔下照片挑選器，其他畫面照常開啟
         *
         * @param intent 要開啟的畫面
         * @return 使用者選擇的結果；停住或不是挑選照片時為 `null`
         * @throws ActivityNotFoundException [isUnavailable] 是 `true` 時
         */
        override fun onStartActivity(intent: Intent): Instrumentation.ActivityResult? {
            if (intent.type != PHOTO_TYPE) return null
            if (isUnavailable) throw ActivityNotFoundException()
            maximumCounts += intent.readMaximumCount()
            val result = makeResult(if (intent.isOrderedSelection()) pickedFiles else pickedFiles.asReversed())
            if (!isHeld) return result
            heldResult = result
            return null
        }
    }

    /** 停住時攔下挑選器但不回傳結果；登記在 [monitor] 之後，沒有立刻回傳時才輪到它 */
    private val blocker = Instrumentation.ActivityMonitor(
        photoPickerFilter,
        null, // 不直接回傳結果
        true, // 攔下開啟的要求
    )

    /** 開始攔下挑選器 */
    override fun before() {
        InstrumentationRegistry.getInstrumentation().run {
            addMonitor(monitor)
            addMonitor(blocker)
        }
    }

    /** 不再攔下挑選器 */
    override fun after() {
        InstrumentationRegistry.getInstrumentation().run {
            removeMonitor(monitor)
            removeMonitor(blocker)
        }
    }

    /**
     * 還能加入幾張時，挑選器應該有的上限
     *
     * @param remainingCount 還能加入的張數
     * @return 和 [maximumCounts] 比較的值
     */
    fun expectedMaximum(remainingCount: Int): Int =
        if (isPhotoPickerAvailable || remainingCount == 1) remainingCount else UNLIMITED

    /**
     * 使用者完成挑選，停住的挑選器回傳開啟當時的 [pickedFiles]
     *
     * @param screen 目前的畫面，Activity 可以是重建之後的
     * @throws IllegalStateException 沒有停住的挑選器，或 androidx.activity 保存要求的格式改了時
     */
    fun finish(screen: ScreenDriver) {
        val result = checkNotNull(heldResult) { "沒有停住的挑選器" }
        heldResult = null
        val activity = screen.activity
        screen.onMain { activity.finishPendingRequest(result) }
    }

    /**
     * 組成挑選器回傳的結果
     *
     * @param files 選好的照片，依回傳的順序
     * @return 照片的位置；沒有照片時是取消
     */
    private fun makeResult(files: List<File>): Instrumentation.ActivityResult {
        val uris = files.map { Uri.fromFile(it) }
        if (uris.isEmpty()) return Instrumentation.ActivityResult(Activity.RESULT_CANCELED, null)
        val clip = ClipData.newRawUri(null, uris.first())
        uris.drop(1).forEach { clip.addItem(ClipData.Item(it)) }
        return Instrumentation.ActivityResult(Activity.RESULT_OK, Intent().apply { clipData = clip })
    }

    /**
     * 讀取可以選的張數
     *
     * @receiver 開啟挑選器的 intent
     * @return 張數；單選時是 1
     */
    private fun Intent.readMaximumCount(): Int {
        val defaultCount = if (getBooleanExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)) UNLIMITED else 1
        return findExtra("PICK_IMAGES_MAX")?.let { getIntExtra(it, defaultCount) } ?: defaultCount
    }

    /**
     * 是否要求依選取的順序回傳
     *
     * @receiver 開啟挑選器的 intent
     * @return 有要求時為 `true`
     */
    private fun Intent.isOrderedSelection(): Boolean =
        findExtra("PICK_IMAGES_IN_ORDER")?.let { getBooleanExtra(it, false) } ?: false

    /**
     * 找出一個設定的完整名稱；系統與相容的挑選器使用不同的前綴
     *
     * @receiver 開啟挑選器的 intent
     * @param suffix 名稱的結尾
     * @return 完整的名稱；沒有這個設定時為 `null`
     */
    private fun Intent.findExtra(suffix: String): String? = extras?.keySet()?.firstOrNull { it.endsWith(suffix) }
}

/**
 * 寫一張單色的 JPEG
 *
 * @receiver 要寫入的檔案，上層目錄不存在時會建立
 * @param width 寬度
 * @param height 高度
 * @param color 顏色
 * @return 寫好的檔案
 */
internal fun File.writePhoto(
    width: Int,
    height: Int,
    @ColorInt color: Int,
): File {
    checkNotNull(parentFile).mkdirs()
    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).apply { eraseColor(color) }
    outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, 90, it) }
    bitmap.recycle()
    return this
}

/**
 * 讀出單色照片的顏色；JPEG 會讓顏色有些微的差異，所以只回傳最接近的
 *
 * @receiver 內容是單色照片的檔案
 * @param candidates 可能的顏色
 * @return [candidates] 裡最接近的顏色
 */
internal fun File.readPhotoColor(candidates: List<Int>): Int {
    val bitmap = BitmapFactory.decodeFile(path)
    val pixel = bitmap.getPixel(bitmap.width / 2, bitmap.height / 2)
    bitmap.recycle()
    return candidates.minBy { candidate ->
        abs(Color.red(candidate) - Color.red(pixel)) +
            abs(Color.green(candidate) - Color.green(pixel)) +
            abs(Color.blue(candidate) - Color.blue(pixel))
    }
}

/**
 * 準備內容不同的小照片，當作裝置上可以挑選的照片
 *
 * @receiver 放照片的安裝，照片會和它一起刪除
 * @param count 張數
 * @return 寫好的檔案
 */
internal fun TestInstallation.makePickablePhotos(count: Int): List<File> = List(count) { index ->
    File(directories.files, "picked/$index.jpg").writeSmallPhoto(index)
}

/**
 * 在表單以外的地方替訂單加入照片並儲存
 *
 * @receiver 開著正式 App 的畫面
 * @param app 提供帳本的 App
 * @param orderId 訂單編號
 * @param count 張數
 * @param firstIndex 第一張的順序；照片的內容由順序決定，不同訂單要使用不同的範圍
 */
internal fun ScreenDriver.addPhotosElsewhere(
    app: SeededAppRule,
    orderId: String,
    count: Int,
    firstIndex: Int = 0,
) {
    val stagingDirectory = app.installation.paths
        .toStorageLocation()
        .photoStagingDirectory
    val photos = List(count) { offset ->
        val index = firstIndex + offset
        val file = File(stagingDirectory, "elsewhere-$index.jpg").writeSmallPhoto(index)
        OrderPickedPhoto(id = "elsewhere-$index", path = file.path)
    }
    changeOrderElsewhere(app.process, orderId, OrderEditIntent.PhotosImported(photos, failedCount = 0))
}

/**
 * 讀取和張數有關的說明
 *
 * @receiver 開著正式 App 的畫面
 * @param id 說明，參數是張數
 * @param count 張數
 * @return 畫面會顯示的文字
 */
internal fun ScreenDriver.photoNotice(@PluralsRes id: Int, count: Int): String =
    activity.resources.getQuantityString(id, count, count)

/**
 * 點擊「加入照片」，由 [PhotoPickerRule] 回傳結果
 *
 * @receiver 顯示著訂單表單的畫面
 */
internal fun ScreenDriver.tapAddPhotos() {
    scrollAndClick(string(R.string.orders_edit_label_add_photos))
}

/**
 * 點擊「加入照片」並停在挑選的畫面，之後由 [PhotoPickerRule.finish] 回傳結果
 *
 * @receiver 顯示著訂單表單的畫面
 * @param picker 代替系統的照片挑選器
 */
internal fun ScreenDriver.holdPhotoPicker(picker: PhotoPickerRule) {
    val previousCount = picker.maximumCounts.size
    picker.isHeld = true
    tapAddPhotos()
    waitUntil { picker.maximumCounts.size == previousCount + 1 }
}

/**
 * 表單上可以點的縮圖，由左到右
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著訂單表單的畫面
 * @param descriptionId 縮圖朗讀的內容，預設是讀得到的照片
 * @return 符合的縮圖
 */
internal fun ComposeTestRule.thumbnails(
    screen: ScreenDriver,
    @StringRes descriptionId: Int = R.string.orders_edit_label_order_photos,
): SemanticsNodeInteractionCollection =
    onAllNodes(hasContentDescription(screen.string(descriptionId)) and hasClickAction())

/**
 * 等到縮圖剛好有指定的張數
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著訂單表單的畫面
 * @param count 張數
 * @param descriptionId 縮圖朗讀的內容，預設是讀得到的照片
 */
internal fun ComposeTestRule.waitForThumbnails(
    screen: ScreenDriver,
    count: Int,
    @StringRes descriptionId: Int = R.string.orders_edit_label_order_photos,
) {
    waitUntil("有 $count 張縮圖", PHOTO_TIMEOUT_MILLIS) {
        thumbnails(screen, descriptionId).fetchSemanticsNodes(atLeastOneRootRequired = false).size == count
    }
}

/**
 * 捲動到照片區段；縮圖在橫向捲動的列裡，不能直接捲動到縮圖
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著訂單表單的畫面
 */
internal fun ComposeTestRule.scrollToPhotos(screen: ScreenDriver) {
    val notice = screen.string(R.string.orders_edit_message_photo_limit_notice, MAXIMUM_PHOTO_COUNT)
    onNode(hasText(notice)).performScrollTo()
    waitForIdle()
}

/**
 * 點擊一張照片下方的刪除按鈕
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著訂單表單的畫面
 * @param index 第幾張，從 0 開始
 */
internal fun ComposeTestRule.deletePhoto(screen: ScreenDriver, index: Int) {
    scrollToPhotos(screen)
    val label = screen.string(R.string.common_ui_label_delete_photo)
    onAllNodes(hasContentDescription(label) and hasClickAction())[index].performScrollTo().performClick()
    waitForIdle()
}

/**
 * 開著的照片檢視裡可以左右換頁的範圍
 *
 * @receiver 讀取畫面內容的規則
 * @return 換頁的元素；下層表單的縮圖列不在對話框裡，所以不算
 */
internal fun ComposeTestRule.photoPager(): SemanticsNodeInteraction =
    onNode(SemanticsMatcher.keyIsDefined(SemanticsProperties.HorizontalScrollAxisRange) and hasAnyAncestor(isDialog()))

/**
 * 寫一張小照片
 *
 * @receiver 要寫入的檔案
 * @param index 決定顏色的順序
 * @return 寫好的檔案
 */
private fun File.writeSmallPhoto(index: Int): File =
    writePhoto(SMALL_PHOTO_SIZE, SMALL_PHOTO_SIZE, OPAQUE_BLACK + index * COLOR_STEP)
