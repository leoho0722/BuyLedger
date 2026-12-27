@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.platform.telemetry

import com.leoho.buyledger.platform.backend.BackendSettings
import com.leoho.buyledger.platform.backend.FirebaseSettings
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.capabilities.applyConsentOrFailure
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試使用者的選擇怎麼換成 SDK 的開關；SDK 使用替身 */
class DeviceTelemetryCollectorTest {

    /** 寫進 log 的內容 */
    private val warnings = mutableListOf<String>()

    // spectra-scenario: telemetry-transparency / A debug build of the Android app
    /** 驗證不是 release，或 Firebase 的設定缺少任何一項時，已經同意也不建立 SDK；兩者都符合才開始收集 */
    @Test
    fun startTelemetry_不是release或缺少設定_不建立SDK() = runTest {
        // Given
        val firebase =
            FirebaseSettings(projectId = "test", projectNumber = "1", appId = "1:1:android:1", apiKey = "test")
        val collecting =
            BackendSettings(host = "backend.example.invalid", firebase = firebase, collectsTelemetry = true)
        val disabled = listOf(
            collecting.copy(collectsTelemetry = false),
            collecting.copy(firebase = firebase.copy(projectId = "")),
            collecting.copy(firebase = firebase.copy(projectNumber = "")),
            collecting.copy(firebase = firebase.copy(appId = "")),
            collecting.copy(firebase = firebase.copy(apiKey = "")),
        )

        // When
        val callsByBackend = (disabled + collecting).map { backend ->
            val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true)
            var createdCount = 0
            startTelemetry(
                backend = backend,
                makeSdk = { sdk.also { createdCount += 1 } },
                savedConsent = TelemetryConsent.GRANTED,
                scope = CoroutineScope(SupervisorJob() + StandardTestDispatcher(testScheduler)),
                logWarning = { warnings += it },
            ).applyConsent(TelemetryConsent.GRANTED)
            createdCount to sdk.calls.contains("start")
        }

        // Then
        assertEquals(List(disabled.size) { 0 to false } + (1 to true), callsByBackend)
        assertEquals(emptyList(), warnings)
    }

    // spectra-scenario: telemetry-transparency / The Android app is used before the choice or after declining
    /** 驗證還沒選擇或不同意時，啟動與套用都不使用 SDK */
    @Test
    fun start_沒有同意_不啟動SDK() = runTest {
        for (consent in listOf(TelemetryConsent.UNDECIDED, TelemetryConsent.DENIED)) {
            // Given
            val sdk = FakeTelemetrySdk()
            val collector = makeCollector(sdk)

            // When
            collector.start(consent)
            collector.applyConsent(consent)

            // Then
            assertEquals(emptyList(), sdk.calls, "$consent")
        }
    }

    // spectra-scenario: telemetry-transparency / The Android app starts after the user has agreed
    /** 驗證上次已經同意並開始收集時，返回之前就開啟三種紀錄，等待中的當機紀錄照常送出 */
    @Test
    fun start_已經同意而且當機紀錄是開啟_返回之前三種都收集() = runTest {
        // Given
        val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true, hasUnsentReports = { true })

        // When
        makeCollector(sdk).start(TelemetryConsent.GRANTED)

        // Then
        assertEquals(listOf("start", "cancelSnapshots", "usage=true", "performance=true", "crash=true"), sdk.calls)
        assertEquals(emptyList(), warnings)
    }

    // spectra-scenario: telemetry-transparency / The user agrees while using the Android app
    /** 驗證使用中才同意時，刪除同意之前的使用情形與當機紀錄之後才開始收集與送出，執行速度等到下次啟動 */
    @Test
    fun applyConsent_使用中同意_先刪除舊的當機紀錄而且不收集執行速度() = runTest {
        // Given
        val check = CompletableDeferred<Boolean>()
        val sdk = FakeTelemetrySdk(hasUnsentReports = { check.await() })
        val collector = makeCollector(sdk)
        collector.start(TelemetryConsent.UNDECIDED)

        // When
        collector.applyConsent(TelemetryConsent.GRANTED)
        runCurrent()

        // Then
        val prepared = listOf("start", "cancelSnapshots", "deleteUsage")
        assertEquals(prepared + listOf("usage=true", "performance=false", "check"), sdk.calls)

        // When
        check.complete(true)
        advanceUntilIdle()

        // Then
        assertEquals(listOf("deleteCrash", "crash=true"), sdk.calls.drop(6))
    }

    /** 驗證沒有舊的當機紀錄時不刪除，直接開始送出 */
    @Test
    fun applyConsent_沒有舊的當機紀錄_直接開始送出() = runTest {
        // Given
        val sdk = FakeTelemetrySdk()

        // When
        makeCollector(sdk).applyConsent(TelemetryConsent.GRANTED)
        advanceUntilIdle()

        // Then
        val prepared = listOf("start", "cancelSnapshots", "deleteUsage")
        assertEquals(prepared + listOf("usage=true", "performance=false", "check", "crash=true"), sdk.calls)
    }

    // spectra-scenario: telemetry-transparency / The app is closed while old crash reports are being deleted
    /** 驗證上次同意之後、刪除完成之前就結束時，下次啟動先刪除舊的當機紀錄 */
    @Test
    fun start_已經同意但是當機紀錄還沒開啟_先刪除舊的紀錄() = runTest {
        // Given
        val sdk = FakeTelemetrySdk(hasUnsentReports = { true })

        // When
        makeCollector(sdk).start(TelemetryConsent.GRANTED)
        advanceUntilIdle()

        // Then
        val collected = listOf("usage=true", "performance=true", "check", "deleteCrash", "crash=true")
        assertEquals(listOf("start", "cancelSnapshots") + collected, sdk.calls)
        assertEquals(emptyList(), warnings)
    }

    // spectra-scenario: telemetry-transparency / The user turns the collection off
    /** 驗證收集中改成不同意時，三種都停止並刪除使用情形與還沒開始傳送的當機紀錄；再同意時恢復，不重複啟動、刪除或檢查 */
    @Test
    fun applyConsent_收集中改成不同意再同意_停止之後恢復() = runTest {
        // Given
        val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true)
        val collector = makeCollector(sdk)
        collector.start(TelemetryConsent.GRANTED)
        sdk.calls.clear()

        // When
        collector.applyConsent(TelemetryConsent.DENIED)

        // Then
        val stopped = listOf("usage=false", "performance=false", "crash=false", "deleteUsage", "deleteCrash")
        assertEquals(stopped, sdk.calls)

        // When
        repeat(2) {
            collector.applyConsent(TelemetryConsent.GRANTED)
            advanceUntilIdle()
        }

        // Then
        val resumed = listOf("usage=true", "performance=true", "check", "crash=true")
        val unchanged = listOf("usage=true", "performance=true", "crash=true")
        assertEquals(resumed + unchanged, sdk.calls.drop(5))
    }

    /** 驗證停止時其中一項失敗，其他的仍會停止與刪除，並回報失敗 */
    @Test
    fun applyConsent_停止時其中一項失敗_其他的仍停止而且回報失敗() = runTest {
        val stopped = listOf("usage=false", "performance=false", "crash=false", "deleteUsage", "deleteCrash")
        for (failingCall in stopped) {
            // Given
            val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true)
            val collector = makeCollector(sdk)
            collector.start(TelemetryConsent.GRANTED)
            sdk.calls.clear()
            sdk.failingCall = failingCall

            // When
            val isApplied = collector.applyConsentOrFailure(TelemetryConsent.DENIED)

            // Then
            assertFalse(isApplied, failingCall)
            assertEquals(stopped, sdk.calls, failingCall)
        }
    }

    // spectra-scenario: telemetry-transparency / The user turns the collection off
    /** 驗證還在等待刪除舊紀錄時改成不同意，不用等它完成就停止，完成後也不開始送出 */
    @Test
    fun applyConsent_等待刪除時改成不同意_立刻停止而且不送出當機紀錄() = runTest {
        // Given
        val check = CompletableDeferred<Boolean>()
        val sdk = FakeTelemetrySdk(hasUnsentReports = { check.await() })
        val collector = makeCollector(sdk)
        collector.applyConsent(TelemetryConsent.GRANTED)
        runCurrent()

        // When
        collector.applyConsent(TelemetryConsent.DENIED)
        val stopTime = currentTime
        val callsAfterStopping = sdk.calls.toList()
        check.complete(true)
        advanceUntilIdle()

        // Then
        assertEquals(0, stopTime)
        assertTrue("usage=false" in callsAfterStopping)
        assertFalse("crash=true" in sdk.calls)
    }

    /** 驗證 SDK 一直沒有整理好舊紀錄時不送出當機紀錄並記錄原因，其他紀錄照常收集，之後仍能改成不同意 */
    @Test
    fun applyConsent_等不到舊的當機紀錄_不送出而且之後仍能改成不同意() = runTest {
        // Given
        val sdk = FakeTelemetrySdk(hasUnsentReports = { CompletableDeferred<Boolean>().await() })
        val collector = makeCollector(sdk)

        // When
        val isApplied = collector.applyConsentOrFailure(TelemetryConsent.GRANTED)
        advanceUntilIdle()
        val isStopped = collector.applyConsentOrFailure(TelemetryConsent.DENIED)

        // Then
        assertTrue(isApplied)
        assertTrue(isStopped)
        assertEquals(1, warnings.size)
        assertFalse("crash=true" in sdk.calls)
        assertEquals("deleteCrash", sdk.calls.last())
    }

    /** 驗證啟動時 SDK 失敗，只記錄錯誤的種類，不影響 App 啟動 */
    @Test
    fun start_SDK啟動失敗_只記錄種類() = runTest {
        // Given
        val sdk = FakeTelemetrySdk(onStart = { error("customer") })

        // When
        makeCollector(sdk).start(TelemetryConsent.GRANTED)
        advanceUntilIdle()

        // Then
        assertEquals(1, warnings.size)
        assertTrue("IllegalStateException" in warnings.single())
        assertFalse("customer" in warnings.single())
        assertEquals(listOf("start"), sdk.calls)
    }

    /** 驗證啟動之後取消快照失敗時，仍能改成不同意；再同意時重做，而且不重複啟動 */
    @Test
    fun start_取消快照失敗_仍能停止而且再同意時重做() = runTest {
        // Given
        val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true)
        sdk.failingCall = "cancelSnapshots"
        val collector = makeCollector(sdk)

        // When
        collector.start(TelemetryConsent.GRANTED)

        // Then
        assertEquals(listOf("start", "cancelSnapshots"), sdk.calls)
        assertEquals(1, warnings.size)

        // When
        sdk.calls.clear()
        val isStopped = collector.applyConsentOrFailure(TelemetryConsent.DENIED)

        // Then
        assertTrue(isStopped)
        val stopped = listOf("usage=false", "performance=false", "crash=false", "deleteUsage", "deleteCrash")
        assertEquals(stopped, sdk.calls)

        // When
        sdk.calls.clear()
        sdk.failingCall = null
        collector.applyConsent(TelemetryConsent.GRANTED)
        advanceUntilIdle()

        // Then
        val resumed = listOf("cancelSnapshots", "usage=true", "performance=true", "check", "crash=true")
        assertEquals(resumed, sdk.calls)
    }

    // spectra-scenario: telemetry-transparency / The user agrees while using the Android app
    /** 驗證使用中同意但是沒有刪除同意之前的使用情形時不收集，再同意時先刪除才開始 */
    @Test
    fun applyConsent_刪除舊的使用情形失敗_不收集而且再同意時先刪除() = runTest {
        // Given
        val sdk = FakeTelemetrySdk()
        sdk.failingCall = "deleteUsage"
        val collector = makeCollector(sdk)

        // When
        val isApplied = collector.applyConsentOrFailure(TelemetryConsent.GRANTED)

        // Then
        assertFalse(isApplied)
        assertFalse("usage=true" in sdk.calls)

        // When
        sdk.calls.clear()
        sdk.failingCall = null
        collector.applyConsent(TelemetryConsent.GRANTED)
        advanceUntilIdle()

        // Then
        val expected = listOf("deleteUsage", "usage=true", "performance=false", "check", "crash=true")
        assertEquals(expected, sdk.calls)
    }

    /** 驗證啟動時 SDK 失敗，改成不同意之後再同意時，先刪除先前的使用情形才開始收集 */
    @Test
    fun applyConsent_SDK啟動失敗後改成不同意再同意_先刪除使用情形() = runTest {
        // Given
        var canStart = false
        val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true, onStart = { check(canStart) })
        val collector = makeCollector(sdk)
        collector.start(TelemetryConsent.GRANTED)
        collector.applyConsent(TelemetryConsent.DENIED)
        assertEquals(listOf("start"), sdk.calls)

        // When
        canStart = true
        sdk.calls.clear()
        collector.applyConsent(TelemetryConsent.GRANTED)

        // Then
        assertEquals(listOf("start", "cancelSnapshots", "deleteUsage", "usage=true"), sdk.calls.take(4))
    }

    // spectra-scenario: telemetry-transparency / The user turns the collection off
    /** 驗證停止時沒有關閉或刪除使用情形，再同意時先刪除才開始收集 */
    @Test
    fun applyConsent_停止使用情形失敗_再同意時先刪除() = runTest {
        for (failingCall in listOf("usage=false", "deleteUsage")) {
            // Given
            val sdk = FakeTelemetrySdk(isCrashCollectionEnabled = true)
            val collector = makeCollector(sdk)
            collector.start(TelemetryConsent.GRANTED)
            sdk.failingCall = failingCall
            collector.applyConsentOrFailure(TelemetryConsent.DENIED)

            // When
            sdk.calls.clear()
            sdk.failingCall = null
            collector.applyConsent(TelemetryConsent.GRANTED)

            // Then
            assertEquals(listOf("deleteUsage", "usage=true"), sdk.calls.take(2), failingCall)
        }
    }

    /**
     * 建立受測的物件；工作和正式的行程一樣，其中一項失敗不影響其他的
     *
     * @param sdk SDK 的替身
     * @return 受測的物件
     */
    private fun TestScope.makeCollector(sdk: TelemetrySdk): DeviceTelemetryCollector = DeviceTelemetryCollector(
        sdk = sdk,
        scope = CoroutineScope(SupervisorJob() + StandardTestDispatcher(testScheduler)),
        logWarning = { warnings += it },
    )

    /**
     * 依序記下呼叫的 SDK
     *
     * @property isCrashCollectionEnabled 保存的當機紀錄開關，隨 [setCrashCollection] 改變
     * @property hasUnsentReports 檢查舊紀錄的結果
     * @property onStart 啟動時執行的內容
     */
    private class FakeTelemetrySdk(
        override var isCrashCollectionEnabled: Boolean = false,
        private val hasUnsentReports: suspend () -> Boolean = { false },
        private val onStart: () -> Unit = {},
    ) : TelemetrySdk {

        /** 依序記下的呼叫 */
        val calls = mutableListOf<String>()

        /** 記下之後丟出例外的呼叫；都成功時為 `null` */
        var failingCall: String? = null

        /** 記下啟動，再執行 [onStart] */
        override fun start() {
            record("start")
            onStart()
        }

        /** 記下取消快照 */
        override fun cancelMemorySnapshots() = record("cancelSnapshots")

        /**
         * 記下使用情形的開關
         *
         * @param isEnabled 是否收集
         */
        override fun setUsageCollection(isEnabled: Boolean) = record("usage=$isEnabled")

        /** 記下刪除使用情形 */
        override fun deleteUsageRecords() = record("deleteUsage")

        /**
         * 記下執行速度的開關
         *
         * @param isEnabled 是否收集
         */
        override fun setPerformanceCollection(isEnabled: Boolean) = record("performance=$isEnabled")

        /**
         * 記下並保存當機紀錄的開關
         *
         * @param isEnabled 是否送出
         */
        override fun setCrashCollection(isEnabled: Boolean) {
            record("crash=$isEnabled")
            isCrashCollectionEnabled = isEnabled
        }

        /**
         * 記下檢查舊紀錄
         *
         * @return [hasUnsentReports] 的結果
         */
        override suspend fun hasUnsentCrashReports(): Boolean {
            record("check")
            return hasUnsentReports()
        }

        /** 記下刪除當機紀錄 */
        override fun deleteUnsentCrashReports() = record("deleteCrash")

        /**
         * 記下一個呼叫
         *
         * @param call 呼叫的名稱與內容
         * @throws IllegalStateException 是 [failingCall] 時
         */
        private fun record(call: String) {
            calls += call
            check(call != failingCall) { "$call 失敗" }
        }
    }
}
