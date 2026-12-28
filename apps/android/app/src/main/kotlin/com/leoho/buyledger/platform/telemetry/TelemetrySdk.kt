package com.leoho.buyledger.platform.telemetry

import android.content.Context
import android.os.Build
import android.os.ProfilingManager
import com.google.firebase.FirebaseApp
import com.google.firebase.analytics.FirebaseAnalytics
import com.google.firebase.crashlytics.FirebaseCrashlytics
import com.google.firebase.perf.FirebasePerformance
import com.leoho.buyledger.platform.backend.FirebaseSettings
import com.leoho.buyledger.platform.backend.toFirebaseOptions
import kotlinx.coroutines.tasks.await

/** 收集使用情形、當機與執行速度的 SDK；每一種開關由 SDK 保存，下次啟動仍然有效 */
internal interface TelemetrySdk {

    /** 保存的當機紀錄開關；[start] 之後才能讀取 */
    val isCrashCollectionEnabled: Boolean

    /** 啟動 SDK，每次執行只能呼叫一次；其他成員都要在這之後使用 */
    fun start()

    /**
     * 取消 SDK 啟動時登記的記憶體快照，在 [start] 之後立刻呼叫
     *
     * 快照有帳本與使用者的金鑰，會留在 App 的目錄；當機紀錄不需要它
     */
    fun cancelMemorySnapshots()

    /**
     * 開始或停止收集使用情形
     *
     * @param isEnabled 為 `true` 時收集
     */
    fun setUsageCollection(isEnabled: Boolean)

    /** 刪除裝置上的使用情形，並換掉 SDK 給這個 App 的識別碼；停止收集時也有效 */
    fun deleteUsageRecords()

    /**
     * 開始或停止收集執行速度
     *
     * @param isEnabled 為 `true` 時收集
     */
    fun setPerformanceCollection(isEnabled: Boolean)

    /**
     * 開始或停止送出當機紀錄；停止時當機紀錄仍會留在裝置上，下次開啟時一起送出
     *
     * @param isEnabled 為 `true` 時送出
     */
    fun setCrashCollection(isEnabled: Boolean)

    /**
     * 等 SDK 整理好之前留在裝置上的當機紀錄；每次執行只能呼叫一次，SDK 啟動失敗時不會返回
     *
     * @return 有還沒送出的紀錄時為 `true`
     */
    suspend fun hasUnsentCrashReports(): Boolean

    /** 刪除裝置上還沒開始傳送的當機紀錄；停止送出時才有作用 */
    fun deleteUnsentCrashReports()
}

/**
 * 以 Firebase 收集
 *
 * 使用預設的 FirebaseApp，建立時就會裝上當機處理器，所以只能在使用者同意後呼叫 [start]
 *
 * @property context application context
 * @property settings Firebase 專案的設定，每一項都要有內容
 */
internal class FirebaseTelemetrySdk(
    private val context: Context,
    private val settings: FirebaseSettings,
) : TelemetrySdk {

    /** 當機紀錄 */
    private val crashlytics: FirebaseCrashlytics
        get() = FirebaseCrashlytics.getInstance()

    /** Crashlytics 保存的開關；預設的 FirebaseApp 建立之後才能讀取 */
    override val isCrashCollectionEnabled: Boolean
        get() = crashlytics.isCrashlyticsCollectionEnabled

    /** 建立預設的 FirebaseApp，當機處理器也在這時裝上 */
    override fun start() {
        FirebaseApp.initializeApp(context, settings.toFirebaseOptions())
    }

    /**
     * 取消這個行程全部的快照；App 自己沒有登記過
     *
     * Crashlytics 在 Android 17 以上初始化時一定會要求系統產生，主控台的開關只決定要不要上傳
     */
    override fun cancelMemorySnapshots() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.CINNAMON_BUN) return
        context.getSystemService(ProfilingManager::class.java)?.clearProfilingTriggers()
    }

    /**
     * 開始或停止 Analytics 的收集
     *
     * @param isEnabled 為 `true` 時收集
     */
    override fun setUsageCollection(isEnabled: Boolean) {
        FirebaseAnalytics.getInstance(context).setAnalyticsCollectionEnabled(isEnabled)
    }

    /** 刪除 Analytics 在裝置上的紀錄，並換掉識別碼 */
    override fun deleteUsageRecords() = FirebaseAnalytics.getInstance(context).resetAnalyticsData()

    /**
     * 開始或停止 Performance Monitoring 的收集
     *
     * @param isEnabled 為 `true` 時收集
     */
    override fun setPerformanceCollection(isEnabled: Boolean) {
        FirebasePerformance.getInstance().isPerformanceCollectionEnabled = isEnabled
    }

    /**
     * 開始或停止送出 Crashlytics 的當機紀錄
     *
     * @param isEnabled 為 `true` 時送出
     */
    override fun setCrashCollection(isEnabled: Boolean) {
        crashlytics.setCrashlyticsCollectionEnabled(isEnabled)
    }

    /**
     * 等 Crashlytics 整理好之前留在裝置上的當機紀錄
     *
     * @return 有還沒送出的紀錄時為 `true`
     */
    override suspend fun hasUnsentCrashReports(): Boolean = crashlytics.checkForUnsentReports().await()

    /** 刪除 Crashlytics 還沒開始傳送的當機紀錄 */
    override fun deleteUnsentCrashReports() = crashlytics.deleteUnsentReports()
}
