package com.leoho.buyledger.testing

import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.AppDirectories
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.platform.LedgerPaths
import com.leoho.buyledger.shared.bridge.AndroidPlatformBindings
import java.io.File
import java.time.ZoneId
import kotlin.time.Instant

/**
 * 和裝置上的 App 隔離的一次安裝：有自己的檔案，[start] 與 [stop] 代表行程的開始與結束
 *
 * @param name 測試類別的名稱，也是檔案目錄的名稱
 */
class TestInstallation(name: String) {

    /** 受測 App 的行程，正式的畫面由它取得行程層級的物件 */
    private val application =
        InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as TestBuyLedgerApplication

    /** 這次安裝的全部檔案 */
    private val root = File(application.cacheDir, name)

    /** App 自己的檔案所在的位置，平台功能也由它取得檔案 */
    val directories = AppDirectories(files = File(root, "files"), noBackup = File(root, "no_backup"))

    /** 帳本的位置 */
    val paths: LedgerPaths = directories.ledgerPaths

    /** 執行中的行程 */
    private var process: TestProcess? = null

    /** 上一次 [start] 使用的設定，[restart] 沿用 */
    private var lastSettings: ProcessSettings? = null

    init {
        // 上一次中斷時可能留下檔案
        root.deleteRecursively()
        directories.files.mkdirs()
        directories.noBackup.mkdirs()
    }

    /**
     * 開始一個新的行程，之後開啟的 `MainActivity` 使用它的物件
     *
     * @param overrides 決定平台功能使用替身或正式的實作，一般用 [withFakePlatform]；接收者是正式的平台功能，參數是取得目前 Activity 的途徑
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @param holdsIo 是否一開始就暫停讀寫 App 自己的檔案，由 [TestProcess.ioGate] 繼續
     * @param now App 看到的現在時間；使用種子資料時傳入 [SeedFixtures.NOW]
     * @param timeZone 一開始的時區，之後由 [TestProcess.timeZone] 更改；使用種子資料時傳入 [SeedFixtures.TIME_ZONE]
     * @return 還沒開始啟動準備的行程
     * @throws IllegalStateException 上一個行程還沒結束時
     */
    fun start(
        overrides: AndroidPlatformBindings.(ActivityBridge) -> AndroidPlatformBindings,
        faults: LedgerFaults = LedgerFaults(),
        holdsIo: Boolean = false,
        now: Instant = TestProcess.DEFAULT_NOW,
        timeZone: ZoneId = TestProcess.TIME_ZONE,
    ): TestProcess {
        check(process == null) { "上一個行程還沒結束" }
        val settings = ProcessSettings(overrides, faults, now)
        lastSettings = settings
        return launch(settings, holdsIo, timeZone)
    }

    /**
     * 結束行程，再以相同的設定開始下一個，代表系統終止行程之後使用者又開啟 App；要先關閉或重建畫面
     *
     * 換掉的平台功能、失敗與現在時間和 [start] 相同，時區和結束時相同；不會暫停讀寫檔案
     *
     * 替身要在兩個行程之間保留內容時，在 [start] 的 `overrides` 之外建立
     *
     * @return 還沒開始啟動準備的新行程
     * @throws IllegalStateException 沒有執行中的行程時
     */
    fun restart(): TestProcess {
        val previous = checkNotNull(process) { "還沒有開始行程" }
        val settings = checkNotNull(lastSettings)
        val timeZone = previous.timeZone.value
        stop()
        return launch(settings, holdsIo = false, timeZone)
    }

    /** 結束行程，檔案留給下一個行程；要先關閉畫面 */
    fun stop() {
        application.replacedDependencies = null
        process?.stop()
        process = null
    }

    /** 結束行程並刪除全部檔案 */
    fun delete() {
        stop()
        root.deleteRecursively()
    }

    /**
     * 開始一個行程
     *
     * @param settings 重新啟動之後也相同的設定
     * @param holdsIo 是否一開始就暫停讀寫 App 自己的檔案
     * @param timeZone 一開始的時區
     * @return 還沒開始啟動準備的行程
     */
    private fun launch(
        settings: ProcessSettings,
        holdsIo: Boolean,
        timeZone: ZoneId,
    ): TestProcess {
        val started = TestProcess(
            application,
            directories,
            settings.overrides,
            settings.faults,
            holdsIo,
            settings.now,
            timeZone,
        )
        process = started
        application.replacedDependencies = started.dependencies
        return started
    }

    /**
     * 重新啟動之後也相同的設定，見 [start]
     *
     * @property overrides 換掉正式的平台功能
     * @property faults 帳本的讀取與寫入要發生的失敗
     * @property now App 看到的現在時間
     */
    private class ProcessSettings(
        val overrides: AndroidPlatformBindings.(ActivityBridge) -> AndroidPlatformBindings,
        val faults: LedgerFaults,
        val now: Instant,
    )
}
