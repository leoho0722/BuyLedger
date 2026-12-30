package com.leoho.buyledger.optimizedtest

import android.content.res.Resources
import android.os.SystemClock
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.BySelector
import androidx.test.uiautomator.Direction
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.UiObject2
import androidx.test.uiautomator.Until

/** 縮減過的 App 的套件名稱；和正式版不同，清除資料時不會動到裝置上正式版的帳本 */
private const val PACKAGE_NAME = "com.leoho.buyledger.optimized"

/** 等畫面或行程改變的時間上限，以毫秒計；模擬器忙碌時第一次開啟較慢 */
private const val TIMEOUT_MILLIS = 20_000L

/** 再檢查一次行程之前等待的時間，以毫秒計 */
private const val POLLING_MILLIS = 250L

/** 系統列出的工作裡屬於 App 的那一個，第一組是工作編號 */
private val taskPattern = Regex("""taskId=(\d+): ${Regex.escape(PACKAGE_NAME)}/""")

/**
 * 從外面操作縮減過的 App
 *
 * 只看得到畫面上的內容，不引用 App 的類別：R8 會改名，為了測試加保留規則等於改掉要測的東西
 */
internal class OptimizedApp {

    /** 操作裝置 */
    private val device = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation())

    /** App 的字串資源，語言和裝置相同 */
    private val resources: Resources =
        InstrumentationRegistry
            .getInstrumentation()
            .context
            .createPackageContext(PACKAGE_NAME, 0)
            .resources

    /** 清除 App 的資料，再像第一次安裝一樣開啟 */
    fun startFresh() {
        device.executeShellCommand("pm clear $PACKAGE_NAME")
        open()
        tap("launch_onboarding_button_decline")
    }

    /** 從主畫面的圖示開啟 App；還在最近使用的畫面裡時回到原本的工作 */
    fun open() {
        device.executeShellCommand(
            "am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER " +
                "-n $PACKAGE_NAME/com.leoho.buyledger.MainActivity",
        )
        check(device.wait(Until.hasObject(By.pkg(PACKAGE_NAME)), TIMEOUT_MILLIS)) { "App 沒有開啟" }
    }

    /**
     * 回到主畫面，再由系統終止背景的行程並重新開啟；和記憶體不足時相同，畫面的狀態會保存
     */
    fun killInBackgroundAndReopen() {
        val processId = processId()
        check(processId.isNotEmpty()) { "App 沒有在執行" }
        device.pressHome()
        // 剛離開畫面的行程還不算背景，系統不會終止它
        waitUntil("系統沒有終止行程") {
            device.executeShellCommand("am kill $PACKAGE_NAME")
            processId().isEmpty()
        }
        open()
        waitUntil("App 沒有開始新的行程") { processId().let { it.isNotEmpty() && it != processId } }
    }

    /** 強制停止 App 再開啟，不保留畫面的狀態 */
    fun forceStopAndReopen() {
        device.executeShellCommand("am force-stop $PACKAGE_NAME")
        waitUntil("App 沒有停止") { processId().isEmpty() }
        open()
    }

    /**
     * 回到主畫面，再從最近使用的畫面移除 App；系統保存的畫面狀態也一起移除
     *
     * 最近使用的畫面由桌面 App 提供，操作方式每個裝置不同，所以直接要求系統移除，和在那裡滑掉 App 是同一個功能
     */
    fun removeFromRecents() {
        val taskId = checkNotNull(taskId()) { "App 沒有開著的工作" }
        device.pressHome()
        check(device.wait(Until.gone(By.pkg(PACKAGE_NAME)), TIMEOUT_MILLIS)) { "App 還在畫面上" }
        device.executeShellCommand("am stack remove $taskId")
        waitUntil("App 還在最近使用的畫面") { taskId() == null }
    }

    /**
     * 點選畫面上的文字或有說明的按鈕，看不到時往下捲
     *
     * @param name 字串資源的名稱
     */
    fun tap(name: String) {
        val label = string(name)
        reveal(By.text(label), By.desc(label)).click()
    }

    /**
     * 點選不是來自字串資源的文字
     *
     * @param text 畫面上的文字
     */
    fun tapText(text: String) {
        reveal(By.text(text)).click()
    }

    /**
     * 輸入文字，取代原本的內容
     *
     * @param fieldName 欄位名稱的字串資源
     * @param text 要輸入的文字
     */
    fun type(fieldName: String, text: String) {
        field(fieldName).text = text
    }

    /**
     * 讀取欄位的內容
     *
     * @param fieldName 欄位名稱的字串資源
     * @return 欄位裡的文字
     */
    fun fieldText(fieldName: String): String = field(fieldName).text.orEmpty()

    /**
     * 等到畫面出現文字
     *
     * @param text 畫面上的文字
     */
    fun waitForText(text: String) {
        check(device.wait(Until.hasObject(By.text(text)), TIMEOUT_MILLIS)) { "畫面沒有出現「$text」" }
    }

    /**
     * 等到畫面出現來自字串資源的文字
     *
     * @param name 字串資源的名稱
     */
    fun waitForLabel(name: String) {
        waitForText(string(name))
    }

    /**
     * 等到畫面出現返回鍵，也就是不在分頁的第一個畫面
     */
    fun waitForBackButton() {
        val label = string("action_back")
        check(device.wait(Until.hasObject(By.desc(label)), TIMEOUT_MILLIS)) { "畫面沒有返回鍵" }
    }

    /**
     * 等到畫面沒有這段文字
     *
     * @param name 字串資源的名稱
     */
    fun waitUntilGone(name: String) {
        val label = string(name)
        check(device.wait(Until.gone(By.text(label)), TIMEOUT_MILLIS)) { "畫面還有「$label」" }
    }

    /**
     * 找出輸入欄
     *
     * 欄位裡有提示文字等內容時，欄位名稱由輸入欄的下一層提供
     *
     * @param fieldName 欄位名稱的字串資源
     * @return 輸入欄
     */
    private fun field(fieldName: String): UiObject2 {
        val label = By.desc(string(fieldName))
        val input = "android.widget.EditText"
        return reveal(By.clazz(input).hasChild(label), By.copy(label).clazz(input))
    }

    /**
     * 找出畫面上的元素，看不到時往下捲，到底之後往回捲
     *
     * @param selectors 找的方式，符合任何一個就可以
     * @return 找到的元素
     * @throws IllegalStateException 逾時仍找不到時
     */
    private fun reveal(vararg selectors: BySelector): UiObject2 {
        val deadline = SystemClock.uptimeMillis() + TIMEOUT_MILLIS
        var direction = Direction.DOWN
        while (SystemClock.uptimeMillis() < deadline) {
            selectors.firstNotNullOfOrNull(device::findObject)?.let { return it }
            // 由外往內是整個畫面、sheet；最後一個是最上層的清單
            val list = device.findObjects(By.scrollable(true)).lastOrNull()
            if (list == null) {
                SystemClock.sleep(POLLING_MILLIS)
            } else if (!list.scroll(direction, SCROLL_FRACTION)) {
                direction = Direction.reverse(direction)
            }
        }
        error("畫面沒有 ${selectors.joinToString(" 或 ")}")
    }

    /**
     * 讀取 App 的字串
     *
     * @param name 字串資源的名稱
     * @return 裝置語言的文字
     */
    private fun string(name: String): String {
        val id = resources.getIdentifier(name, "string", PACKAGE_NAME)
        check(id != 0) { "App 沒有字串 $name" }
        return resources.getString(id)
    }

    /**
     * 讀取 App 目前的行程編號
     *
     * @return 行程編號；沒有在執行時是空字串
     */
    private fun processId(): String = device.executeShellCommand("pidof $PACKAGE_NAME").trim()

    /**
     * 讀取 App 目前的工作編號，不在畫面上時也讀得到
     *
     * @return 工作編號；沒有開著的工作時為 `null`
     */
    private fun taskId(): String? = taskPattern.find(device.executeShellCommand("am stack list"))?.groupValues?.get(1)

    /**
     * 重複檢查到條件成立
     *
     * @param failure 超過時間時的說明
     * @param condition 要等的條件
     * @throws IllegalStateException 超過時間仍不成立時
     */
    private fun waitUntil(failure: String, condition: () -> Boolean) {
        val deadline = SystemClock.uptimeMillis() + TIMEOUT_MILLIS
        while (!condition()) {
            check(SystemClock.uptimeMillis() < deadline) { failure }
            SystemClock.sleep(POLLING_MILLIS)
        }
    }

    private companion object {

        /** 每次捲動的距離佔清單高度的比例；小於一個畫面，才不會跳過元素 */
        const val SCROLL_FRACTION = 0.5f
    }
}
