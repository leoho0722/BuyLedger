package com.leoho.buyledger

import android.app.Application
import androidx.lifecycle.ProcessLifecycleOwner
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.platform.DeviceTimeZone
import com.leoho.buyledger.platform.backend.BackendSettings
import com.leoho.buyledger.platform.makePlatformBindings
import com.leoho.buyledger.shared.bridge.SharedStartResult
import com.leoho.buyledger.shared.bridge.appSharedEnvironment
import com.leoho.buyledger.shared.bridge.startSharedKoin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlin.time.Clock

/**
 * App 的行程
 *
 * 系統也會為了備份等工作建立行程，此時沒有畫面，所以啟動時不可以開啟資料庫或清理照片
 */
open class BuyLedgerApplication : Application() {

    /** 平台能力取得目前 Activity 的途徑，和 Activity 使用同一個 */
    private val activityBridge = ActivityBridge()

    /** App 自己的檔案所在的位置；系統接上 context 之後才能取得，所以用到時才建立 */
    private val directories by lazy { AppDirectories(files = filesDir, noBackup = noBackupFilesDir) }

    /** 裝置目前的時區，畫面與共用模組使用同一個 */
    private val deviceTimeZone by lazy { DeviceTimeZone(this) }

    /** 和行程同壽命的工作 */
    private val processScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** 整個行程共用的物件；第一個 Activity 才取用，系統時鐘只在這裡讀取 */
    open val dependencies: AppDependencies by lazy {
        AppDependencies(
            context = this,
            directories = directories,
            environment = appSharedEnvironment(),
            activityBridge = activityBridge,
            timeZone = deviceTimeZone.zone,
            clock = Clock.System,
            processLifecycle = ProcessLifecycleOwner.get().lifecycle,
            processScope = processScope,
            ioDispatcher = Dispatchers.IO,
        )
    }

    /**
     * 建立共用物件的容器，這時會讀完偏好設定；資料庫等到第一個畫面做啟動準備時才開啟
     *
     * @throws IllegalStateException 這個行程已經建立過容器時
     */
    override fun onCreate() {
        super.onCreate()
        val result = startSharedKoin(
            context = this,
            configuration = directories.ledgerPaths.toSharedConfiguration(allowsCustomAIModels = BuildConfig.DEBUG),
            bindings = makePlatformBindings(
                context = this,
                activityBridge = activityBridge,
                directories = directories,
                backend = BackendSettings.fromBuild(),
                timeZone = deviceTimeZone.zone,
                processLifecycle = ProcessLifecycleOwner.get().lifecycle,
                processScope = processScope,
                ioDispatcher = Dispatchers.IO,
            ),
        )
        check(result == SharedStartResult.STARTED) { "共用容器已經建立過" }
    }
}
