package com.leoho.buyledger.platform.telemetry

import com.leoho.buyledger.platform.backend.BackendSettings
import com.leoho.buyledger.platform.backend.FirebaseSettings
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.Duration.Companion.seconds

/** 等待 SDK 整理舊紀錄的上限；它啟動失敗時不會回報 */
private val unsentReportsTimeout = 10.seconds

/**
 * 建立收集紀錄的能力，保存的選擇是同意時立刻開始收集；在主執行緒呼叫
 *
 * @param backend 後端與 Firebase 的設定
 * @param makeSdk 由齊全的 Firebase 設定建立 SDK，不收集的建置不會呼叫
 * @param savedConsent 保存的選擇
 * @param scope 和行程同壽命的工作，在主執行緒執行
 * @param logWarning 記錄失敗，只寫錯誤的種類
 * @return release 而且 Firebase 的設定齊全時依選擇收集，其他建置都不收集
 */
internal fun startTelemetry(
    backend: BackendSettings,
    makeSdk: (FirebaseSettings) -> TelemetrySdk,
    savedConsent: TelemetryConsent,
    scope: CoroutineScope,
    logWarning: (String) -> Unit,
): TelemetryCollector {
    if (!backend.collectsTelemetry || !backend.firebase.isComplete) return DisabledTelemetryCollector
    return DeviceTelemetryCollector(makeSdk(backend.firebase), scope, logWarning).apply { start(savedConsent) }
}

/** 不收集的實作，除錯建置與沒有設定 Firebase 的建置使用 */
internal object DisabledTelemetryCollector : TelemetryCollector {

    /**
     * 不做任何事
     *
     * @param consent 使用者目前的選擇，不使用
     */
    override suspend fun applyConsent(consent: TelemetryConsent) = Unit
}

/**
 * 依使用者的選擇開始或停止收集
 *
 * 沒有同意時不啟動 SDK：它啟動時就會裝上當機處理器，並開始計時。同意之前留下的紀錄不送出：
 *
 * - 使用情形在開始收集之前刪除。讀不到先前的選擇而重新詢問時，裝置上可能還有同意期間的內容
 * - 當機紀錄先刪除，再開始送出。SDK 保存的開關在刪除之後才開啟，刪除到一半就結束時，下次啟動會重做
 * - 這次啟動之後的網路請求可能還在 SDK 的佇列，所以使用中才同意時，執行速度等到下次啟動才收集
 *
 * @property sdk 收集紀錄的 SDK
 * @property scope 和行程同壽命的工作，在主執行緒執行；內部的狀態只在這裡讀寫
 * @property logWarning 記錄失敗，只寫錯誤的種類
 */
internal class DeviceTelemetryCollector(
    private val sdk: TelemetrySdk,
    private val scope: CoroutineScope,
    private val logWarning: (String) -> Unit,
) : TelemetryCollector {

    /** 目前是否同意 */
    private var isAllowed = false

    /** 這次執行是否已經啟動 SDK */
    private var isStarted = false

    /** 這次執行是否已經取消記憶體快照；失敗時，下次同意再做一次 */
    private var hasCancelledSnapshots = false

    /** 是否還有同意之前或停止之後要刪除的使用情形；刪除之後才能開始收集 */
    private var hasUsageToDelete = true

    /** 這次啟動時就已經同意，可以收集執行速度 */
    private var wasAllowedAtLaunch = false

    /** 刪除同意之前的當機紀錄；SDK 每次執行只能檢查一次，所以重複的要求等同一個結果 */
    private val oldReportsDeletion: Deferred<Unit> by lazy {
        scope.async { if (sdk.hasUnsentCrashReports()) sdk.deleteUnsentCrashReports() }
    }

    /**
     * 啟動時依保存的選擇設定，在主執行緒呼叫一次
     *
     * 已經同意時，返回之前就裝好當機處理器；SDK 不能啟動時這次執行不收集，不影響 App 啟動
     *
     * @param savedConsent 保存的選擇
     */
    fun start(savedConsent: TelemetryConsent) {
        if (savedConsent != TelemetryConsent.GRANTED) return
        wasAllowedAtLaunch = true
        hasUsageToDelete = false
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            callPlatform(onFailure = { logWarning("啟動時不能開始收集：${it.javaClass.simpleName}") }) { allow() }
        }
    }

    /**
     * 套用使用者改變後的選擇，返回時已經生效；同意時，當機紀錄可能要等舊的刪除之後才開始送出
     *
     * @param consent 使用者目前的選擇
     * @throws Throwable SDK 失敗時；停止收集時其中一項失敗，其他的仍會停止
     */
    override suspend fun applyConsent(consent: TelemetryConsent) = scope
        .async {
            when (consent) {
                TelemetryConsent.GRANTED -> allow()
                TelemetryConsent.UNDECIDED, TelemetryConsent.DENIED -> stop()
            }
        }.await()

    /** 開始收集；當機紀錄可能要等舊的刪除之後才開始，這裡不等待，之後改成不同意才能立刻套用 */
    private fun allow() {
        isAllowed = true
        if (!isStarted) {
            sdk.start()
            isStarted = true
        }
        if (!hasCancelledSnapshots) {
            sdk.cancelMemorySnapshots()
            hasCancelledSnapshots = true
        }
        if (hasUsageToDelete) deleteUsage()
        sdk.setUsageCollection(true)
        // SDK 保存的開關可能還是開啟，例如讀不到先前的選擇而重新詢問時，所以不收集時也要明確關閉
        sdk.setPerformanceCollection(wasAllowedAtLaunch)
        startCrashCollection()
    }

    /** 刪除使用情形；失敗時留下還要刪除的標記 */
    private fun deleteUsage() {
        sdk.deleteUsageRecords()
        hasUsageToDelete = false
    }

    /**
     * 開始送出當機紀錄；還有同意之前的紀錄時，刪除之後才開始
     *
     * SDK 保存的開關已經開啟時，返回之前就開始。不能確認舊的已經刪除時，這次執行不送出，下次啟動再刪除
     */
    private fun startCrashCollection() {
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            callPlatform(onFailure = { logWarning("這次執行不送出當機紀錄：${it.javaClass.simpleName}") }) {
                if (!sdk.isCrashCollectionEnabled) {
                    checkNotNull(withTimeoutOrNull(unsentReportsTimeout) { oldReportsDeletion.await() }) {
                        "等不到舊的當機紀錄"
                    }
                }
                // 等待時使用者可能已經改成不同意
                if (isAllowed) sdk.setCrashCollection(true)
            }
        }
    }

    /**
     * 停止收集，並刪除使用情形與還沒開始傳送的當機紀錄；這次執行沒有啟動過 SDK 時，不為了停止而啟動它
     *
     * 其中一項失敗時仍執行其他的，不會有一種失敗而其他種類繼續收集
     *
     * @throws Throwable 第一個失敗的原因
     */
    private fun stop() {
        isAllowed = false
        hasUsageToDelete = true
        if (!isStarted) return
        val operations = listOf(
            { sdk.setUsageCollection(false) },
            { sdk.setPerformanceCollection(false) },
            { sdk.setCrashCollection(false) },
            { deleteUsage() },
            { sdk.deleteUnsentCrashReports() },
        )
        val failures = operations.mapNotNull { runCatching(it).exceptionOrNull() }
        failures.firstOrNull()?.let {
            // 沒有關閉成功時，刪除之後可能又收集到新的
            hasUsageToDelete = true
            throw it
        }
    }
}
