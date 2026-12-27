package com.leoho.buyledger.platform

import android.net.Uri
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.time.Duration.Companion.seconds
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Rule

/**
 * 以 `MainActivity` 真正的 `ActivityResultRegistry`，檢查挑選器的結果送到哪一個要求
 *
 * [ActivityBridge] 由測試自己建立並登記 Activity，才能決定結果在登記之前或之後送達
 */
class ActivityResultRequestTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 測試的工具，用來代替檔案挑選器 */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("ActivityResultRequestTest")

    /** 系統檔案挑選器的替身 */
    private val picker = HeldDocumentPicker()

    /** 提出要求的工作 */
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** 要開啟的挑選器 */
    private val pickerType = ActivityResultType<String, Uri>(
        key = "ActivityResultRequestTest",
        contract = ActivityResultContracts.CreateDocument(HeldDocumentPicker.ARCHIVE_TYPE),
    )

    /** 受測的途徑 */
    private val bridge = ActivityBridge()

    /** 目前的畫面 */
    private lateinit var screen: ScreenDriver

    /** 開啟 `MainActivity` 並登記到受測的途徑 */
    @BeforeTest
    fun setUp() {
        installation.start(overrides = { withFakePlatform() })
        instrumentation.addMonitor(picker)
        screen = composeRule.launchMainActivity()
        val activity = screen.activity
        screen.onMain { bridge.attach(activity as AppCompatActivity, isRecreated = false) }
    }

    /** 停止等待，移除替身並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        scope.cancel()
        screen.close()
        instrumentation.removeMonitor(picker)
        installation.delete()
    }

    /** 驗證之前的要求留下的結果不會當成新的要求的結果，挑選器也重新開啟 */
    @Test
    fun request_留有之前的結果_只接受這次的結果() {
        // Given
        val abandoned = openPicker()
        runBlocking { withTimeout(10.seconds) { abandoned.cancelAndJoin() } }
        finishPicker(screen.activity, FIRST_DOCUMENT)

        // When
        val request = openPicker()
        composeRule.waitForIdle()
        val isCompletedBeforeChoosing = request.isCompleted
        finishPicker(screen.activity, SECOND_DOCUMENT)

        // Then
        assertFalse(isCompletedBeforeChoosing, "還沒選擇就收到之前的結果")
        assertEquals(SECOND_DOCUMENT, request.result())
    }

    /** 驗證 Activity 重建期間送達的結果，在登記新的 Activity 時交給原本的要求 */
    @Test
    fun request_重建期間送達結果_登記之後收到() {
        // Given
        val request = openPicker()
        val previous = screen.activity

        // When
        val recreated = recreateActivity()
        finishPicker(recreated, FIRST_DOCUMENT)
        screen.onMain {
            bridge.detach(previous as AppCompatActivity)
            bridge.attach(recreated, isRecreated = true)
        }

        // Then
        assertEquals(FIRST_DOCUMENT, request.result())
    }

    /** 驗證 Activity 沒有結束就被銷毀，之後從頭開啟畫面時回報取消，不會一直等待 */
    @Test
    fun request_原本的Activity沒有重建_回報取消() {
        // Given
        val request = openPicker()
        val activity = screen.activity as AppCompatActivity

        // When
        screen.onMain {
            bridge.detach(activity)
            // 以同一個 Activity 代表使用者從頭開啟的畫面
            bridge.attach(activity, isRecreated = false)
        }

        // Then
        assertNull(request.result())
    }

    /**
     * 要求開啟挑選器，等到它開啟
     *
     * @return 等待結果的工作
     */
    private fun openPicker(): Deferred<Uri?> {
        val previousCount = picker.hits
        val request = scope.async { bridge.request(ActivityResultRequest(pickerType, input = "test.zip")) }
        screen.waitUntil { picker.hits == previousCount + 1 }
        return request
    }

    /**
     * 使用者在挑選器選好檔案
     *
     * @param activity 目前的 Activity
     * @param document 選的檔案
     */
    private fun finishPicker(activity: ComponentActivity, document: Uri) {
        screen.onMain { picker.finish(activity, document) }
    }

    /**
     * 重建 Activity，系統保存並還原等待中的結果
     *
     * @return 新的 Activity，還沒有登記到受測的途徑
     */
    private fun recreateActivity(): AppCompatActivity {
        val previous = screen.activity
        screen.recreating { screen.onMain { previous.recreate() } }
        return screen.activity as AppCompatActivity
    }

    /**
     * 等到要求結束
     *
     * @receiver 等待結果的工作
     * @return 要求收到的結果
     */
    private fun Deferred<Uri?>.result(): Uri? = runBlocking { withTimeout(10.seconds) { await() } }

    /** 測試共用的檔案；只比較位置，不讀寫 */
    private companion object {

        /** 第一次選的檔案 */
        val FIRST_DOCUMENT: Uri = Uri.parse("content://documents.test/document/first")

        /** 第二次選的檔案 */
        val SECOND_DOCUMENT: Uri = Uri.parse("content://documents.test/document/second")
    }
}
