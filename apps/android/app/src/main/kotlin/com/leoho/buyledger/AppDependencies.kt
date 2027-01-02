package com.leoho.buyledger

import android.content.Context
import android.util.Log
import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.launch.AndroidLaunchPreparer
import com.leoho.buyledger.launch.LaunchInterruptionCounter
import com.leoho.buyledger.launch.LedgerMoveRecord
import com.leoho.buyledger.launch.LedgerOpenedRecord
import com.leoho.buyledger.launch.SettingsResetNotice
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.platform.OrderPhotoLoader
import com.leoho.buyledger.platform.StagedPhotoWriter
import com.leoho.buyledger.session.ScenePhaseReporter
import com.leoho.buyledger.shared.bridge.AndroidSharedEnvironment
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionOutput
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.StateFlow
import java.io.File
import java.time.ZoneId
import java.util.UUID
import kotlin.time.Clock

/**
 * 整個行程共用的物件，在第一個 Activity 建立時才建立；畫面與 Coordinator 由參數取得需要的部分
 *
 * @param context application context
 * @param directories App 自己的檔案所在的位置
 * @property environment 建立 Store 的共用物件
 * @property activityBridge 需要 Activity 的能力取得目前 Activity 的途徑
 * @property timeZone 裝置目前的時區，顯示日期時使用；和 [environment] 的曆法使用同一個，使用者更改時一起更新
 * @param clock 目前的時間
 * @param processLifecycle 整個行程的生命週期
 * @param processScope 和行程同壽命的工作，在主執行緒執行
 * @param ioDispatcher 讀寫檔案的派送器
 */
class AppDependencies(
    context: Context,
    directories: AppDirectories,
    val environment: AndroidSharedEnvironment,
    val activityBridge: ActivityBridge,
    val timeZone: StateFlow<ZoneId>,
    clock: Clock,
    processLifecycle: Lifecycle,
    processScope: CoroutineScope,
    ioDispatcher: CoroutineDispatcher,
) {

    /** 帳本的位置 */
    private val paths = directories.ledgerPaths

    /** 讀取訂單的照片 */
    val orderPhotoLoader = OrderPhotoLoader(paths.photosDirectory, ioDispatcher)

    /** 把使用者挑選的照片寫成暫存檔 */
    val stagedPhotoWriter = StagedPhotoWriter(
        stagingDirectory = File(paths.toStorageLocation().photoStagingDirectory),
        contentResolver = context.contentResolver,
        makeId = { UUID.randomUUID().toString() },
        ioDispatcher = ioDispatcher,
    )

    /** 偏好設定恢復成預設值之後的說明 */
    val settingsResetNotice = SettingsResetNotice(directories.settingsResetRecord, processScope, ioDispatcher)

    /** App 層級的 Store；取用時才建立，建立後立刻開始啟動準備並開啟資料庫 */
    private val lazySession = lazy {
        val store = environment.makeAppSessionStore(
            AndroidLaunchPreparer(
                ledger = environment.launchLedger(),
                moveRecord = LedgerMoveRecord(directories.ledgerMoveRecord),
                interruptionCounter = LaunchInterruptionCounter(directories.launchInterruptionCount),
                openedRecord = LedgerOpenedRecord(directories.ledgerOpenedRecord),
                movedAsideDirectory = paths.movedAsideDirectory,
                clock = clock,
                ioDispatcher = ioDispatcher,
                logWarning = { Log.w("LedgerLaunch", it) },
            ),
        )
        // 登記時就會回報一次目前的階段
        processLifecycle.addObserver(
            ScenePhaseReporter { store.send(AppSessionIntent.ScenePhaseChanged(it)) },
        )
        store
    }

    /** 整個行程一份的啟動、鎖定與通知狀態；只由 Activity 取用，沒有畫面的行程不可建立 */
    val session: Store<AppSessionState, AppSessionIntent, AppSessionOutput> by lazySession

    /** [session] 是否已經建立 */
    val isSessionCreated: Boolean
        get() = lazySession.isInitialized()

    /** 設定頁顯示的 App 版本，格式是版本加上 build 號，例如 `3.0.0 (426)` */
    val appVersion: String by lazy {
        val packageInfo = context.packageManager.getPackageInfo(context.packageName, 0)
        "${packageInfo.versionName} (${packageInfo.longVersionCode})"
    }
}
