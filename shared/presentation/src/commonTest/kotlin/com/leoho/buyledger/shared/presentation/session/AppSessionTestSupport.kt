@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.currency.FakeCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.settings.FakePreferenceStorage
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope

/** 逐步說明 App 層級 Store 的測試器 */
internal typealias SessionTester = StoreTester<AppSessionState, AppSessionIntent, AppSessionOutput>

/** 送出開始的意圖後一直執行的副作用 */
internal val observingKeys: Set<EffectKey> = setOf(
    AppSessionEffectKey.OBSERVE_LAUNCH,
    AppSessionEffectKey.OBSERVE_PROTECTION,
    AppSessionEffectKey.OBSERVE_LANGUAGE,
    AppSessionEffectKey.OBSERVE_TELEMETRY_CONSENT,
    AppSessionEffectKey.OBSERVE_LATE_FAILURES,
)

/** 重試；不需要確認與解鎖 */
internal val retryOption: LaunchResolutionOption =
    LaunchResolutionOption("retry", needsConfirmation = false, needsUnlock = false)

/** 從另一份資料還原；要先解鎖 */
internal val restoreOption: LaunchResolutionOption =
    LaunchResolutionOption("restoreFromSharedStore", needsConfirmation = false, needsUnlock = true)

/** 移開帳本保留再繼續；要確認也要解鎖 */
internal val moveAsideOption: LaunchResolutionOption =
    LaunchResolutionOption("moveSharedLedgerAside", needsConfirmation = true, needsUnlock = true)

/** 復原打不開的舊版資料；要確認，不必解鎖 */
internal val recoverOption: LaunchResolutionOption =
    LaunchResolutionOption("recoverLegacyStore", needsConfirmation = true, needsUnlock = false)

/** 以空白帳本開始；要確認也要解鎖 */
internal val startEmptyOption: LaunchResolutionOption =
    LaunchResolutionOption("startEmpty", needsConfirmation = true, needsUnlock = true)

/** 再匯入一次已經退役的舊版資料；要確認也要解鎖 */
internal val importRetiredOption: LaunchResolutionOption =
    LaunchResolutionOption("importRetiredStore", needsConfirmation = true, needsUnlock = true)

/**
 * 建立需要使用者處理的啟動結果
 *
 * @param options 可以選擇的處置
 * @param explanation 原因的說明字串
 * @param offersMigrationStatus 是否提供資料遷移狀態頁的入口
 * @param hidesContentWhileLocked 是否要先解鎖才能看到這個畫面
 * @return 上一次處置沒有失敗的結果
 */
internal fun blocked(
    vararg options: LaunchResolutionOption,
    explanation: String = "emptyStore",
    offersMigrationStatus: Boolean = false,
    hidesContentWhileLocked: Boolean = false,
): LaunchReadiness.NeedsResolution = LaunchReadiness.NeedsResolution(
    resolutions = options.toList(),
    explanation = explanation,
    hasFailedResolution = false,
    offersMigrationStatus = offersMigrationStatus,
    hidesContentWhileLocked = hidesContentWhileLocked,
)

/** App 層級 Store 測試使用的依賴 */
internal class AppSessionFixture {

    /** 平台的啟動準備 */
    val preparer: FakeSessionLaunchPreparer = FakeSessionLaunchPreparer()

    /** 解鎖時的本機驗證 */
    val authenticator: FakeUnlockAuthenticator = FakeUnlockAuthenticator()

    /** 幣別清單的快取 */
    val currencyCatalog: FakeCurrencyCatalogProvider = FakeCurrencyCatalogProvider()
    /** 平台收集紀錄的功能 */
    val telemetryCollector: FakeTelemetryCollector = FakeTelemetryCollector()

    /** 保存設定的地方 */
    val storage: FakePreferenceStorage = FakePreferenceStorage()

    /** 關閉後失敗的寫入總數 */
    val lateFailureCounts: MutableStateFlow<Long> = MutableStateFlow(0L)

    /** 要求補讀帳本內容的次數 */
    var reloadFailedReadsCount: Int = 0
        private set

    /** 受測的 Store 使用的 repository，建立 reducer 或 Store 時建立 */
    lateinit var repository: PreferencesRepository

    /**
     * 在建立受測物件之前保存 App 鎖定設定
     *
     * @param isEnabled 是否啟用
     */
    fun saveProtection(isEnabled: Boolean) {
        PreferencesCodec(storage).write(Preferences.defaults.copy(isBiometricUnlockEnabled = isEnabled))
    }

    /**
     * 建立受測的 reducer
     *
     * @param testScope 執行測試的 scope
     * @return 使用這組依賴的 reducer
     */
    fun makeReducer(testScope: TestScope): AppSessionReducer {
        repository = PreferencesRepository(storage, testScope.backgroundScope)
        return AppSessionReducer(
            preparer = preparer,
            preferencesRepository = repository,
            authenticator = authenticator,
            currencyCatalog = currencyCatalog,
            telemetryCollector = telemetryCollector,
            lateFailureCounts = lateFailureCounts,
            reloadFailedReads = ::countReload,
        )
    }

    /**
     * 以建立函式建立受測的 Store
     *
     * @param testScope 執行測試的 scope
     * @param runtime Store 的執行環境
     * @return 已經送出開始意圖的 Store，用完要關閉
     */
    fun openStore(
        testScope: TestScope,
        runtime: StoreRuntime = testScope.makeTestRuntime(),
    ): Store<AppSessionState, AppSessionIntent, AppSessionOutput> {
        repository = PreferencesRepository(storage, testScope.backgroundScope)
        return makeAppSessionStore(
            runtime = runtime,
            preparer = preparer,
            preferencesRepository = repository,
            authenticator = authenticator,
            currencyCatalog = currencyCatalog,
            telemetryCollector = telemetryCollector,
            reloadFailedReads = ::countReload,
        )
    }

    /** 記下一次補讀的要求 */
    private fun countReload() {
        reloadFailedReadsCount += 1
    }

    /**
     * 以窮舉的方式測試，結束時自動確認沒有遺漏
     *
     * @param isProtected 是否啟用 App 鎖定
     * @param runningEffects 測試結束時預期還在執行的副作用
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    fun test(
        isProtected: Boolean = false,
        runningEffects: Set<EffectKey> = observingKeys,
        body: suspend SessionTester.() -> Unit,
    ): TestResult {
        saveProtection(isProtected)
        return testStore({ makeReducer(this) }, runningEffects, body)
    }
}

/**
 * 平台送出一個結果，並說明狀態變化
 *
 * @param fixture 測試使用的依賴
 * @param readiness 平台送出的結果
 * @param change 預期的狀態變化；不傳代表狀態不變
 */
internal fun SessionTester.deliver(
    fixture: AppSessionFixture,
    readiness: LaunchReadiness,
    change: AppSessionState.() -> AppSessionState = { this },
) {
    fixture.preparer.report(readiness)
    receive(ReadinessReceived(readiness), change)
}

/**
 * 處置做完而平台的結果沒有改變，可以再次操作
 *
 * @param fixture 測試使用的依賴
 */
internal fun SessionTester.finishResolving(fixture: AppSessionFixture) {
    receive(ReadinessReceived(fixture.preparer.current)) { prompting { copy(resolvingCode = null) } }
}

/**
 * 開始啟動準備，平台回報需要使用者處理
 *
 * @param fixture 測試使用的依賴
 * @param readiness 平台送出的結果
 */
internal fun SessionTester.startBlocked(fixture: AppSessionFixture, readiness: LaunchReadiness.NeedsResolution) {
    send(Started)
    deliver(fixture, readiness) { copy(phase = LaunchPhase.NeedsResolution(readiness)) }
}

/**
 * App 回到前景，並說明接著讀到的生物辨識種類
 *
 * @param fixture 測試使用的依賴
 * @param change 回到前景當下預期的狀態變化；不傳代表狀態不變
 */
internal fun SessionTester.activate(
    fixture: AppSessionFixture,
    change: AppSessionState.() -> AppSessionState = { this },
) {
    send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.ACTIVE), change)
    val kind = fixture.authenticator.kind
    receive(BiometryKindRead(kind)) { copy(lock = lock.copy(biometryKind = kind)) }
}

/**
 * 開始解鎖驗證後的狀態
 *
 * @return 驗證中的狀態
 */
internal fun AppSessionState.whileAuthenticating(): AppSessionState = copy(lock = lock.copy(isAuthenticating = true))

/**
 * 解鎖成功後的鎖定狀態
 *
 * @return 已解鎖且沒有失敗的狀態
 */
internal fun AppSessionState.unlocked(): AppSessionState = copy(
    lock = lock.copy(
        isLocked = false,
        isAuthenticating = false,
        hasFailedAuthentication = false,
        isScreenLockMissing = false,
    ),
)

/**
 * 解鎖沒有通過後的鎖定狀態
 *
 * @param isScreenLockMissing 是不是因為裝置沒有設定螢幕鎖定
 * @return 仍然鎖住並記下失敗的狀態
 */
internal fun AppSessionState.rejected(isScreenLockMissing: Boolean = false): AppSessionState = copy(
    lock = lock.copy(
        isAuthenticating = false,
        hasFailedAuthentication = true,
        isScreenLockMissing = isScreenLockMissing,
    ),
)

/**
 * 修改處置畫面
 *
 * @param change 處置畫面的變化
 * @return 換上新處置畫面的狀態
 * @throws ClassCastException 目前不是處置畫面時
 */
internal fun AppSessionState.prompting(
    change: LaunchPhase.NeedsResolution.() -> LaunchPhase.NeedsResolution,
): AppSessionState = copy(phase = (phase as LaunchPhase.NeedsResolution).change())
