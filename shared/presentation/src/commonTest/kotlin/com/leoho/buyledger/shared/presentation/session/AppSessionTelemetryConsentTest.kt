@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 App 層級 Store 何時詢問要不要收集紀錄，以及選擇的保存與套用 */
class AppSessionTelemetryConsentTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

    /** 資料可以使用的結果 */
    private val available = LaunchReadiness.DataAvailable(LegacyDataState.ABSENT)

    // spectra-scenario: telemetry-transparency / The first launch asks before anything is collected
    /** 驗證還沒選擇時，資料可以使用之後才詢問，在此之前沒有要求平台收集 */
    @Test
    fun send_還沒選擇而資料可以使用_詢問且不收集() = fixture.test {
        // Given
        send(Started)

        // When / Then
        deliver(fixture, available) {
            assertFalse(needsTelemetryConsent)
            copy(phase = LaunchPhase.DataAvailable, legacyData = LegacyDataState.ABSENT)
                .also { assertTrue(it.needsTelemetryConsent) }
        }
        assertEquals(emptyList(), fixture.telemetryCollector.applied)
    }

    // spectra-scenario: telemetry-transparency / The app lock comes before the question
    /** 驗證鎖定時先蓋住，解鎖之後才詢問 */
    @Test
    fun send_鎖定中_解鎖後才詢問() = fixture.test(isProtected = true) {
        // Given
        send(Started)
        deliver(fixture, available) {
            copy(phase = LaunchPhase.DataAvailable, legacyData = LegacyDataState.ABSENT)
                .also { assertFalse(it.needsTelemetryConsent) }
        }

        // When
        activate(fixture) { whileAuthenticating() }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) {
            unlocked().also { assertTrue(it.needsTelemetryConsent) }
        }
    }

    // spectra-scenario: telemetry-transparency / Allowing starts collection at once
    /** 驗證同意後立刻離開同意頁、保存選擇並要求平台開始收集 */
    @Test
    fun send_同意_保存並開始收集() = fixture.test {
        // Given
        send(Started)
        deliver(fixture, available) { copy(phase = LaunchPhase.DataAvailable, legacyData = LegacyDataState.ABSENT) }

        // When
        choose(isAllowed = true, TelemetryConsent.GRANTED)

        // Then
        assertEquals(TelemetryConsent.GRANTED, PreferencesCodec(fixture.storage).read().telemetryConsent)
        assertEquals(listOf(TelemetryConsent.GRANTED), fixture.telemetryCollector.applied)
    }

    // spectra-scenario: telemetry-transparency / Declining keeps every feature available
    /** 驗證不同意後一樣進入主內容並保存選擇，平台收到的是不同意 */
    @Test
    fun send_不同意_保存並維持不收集() = fixture.test {
        // Given
        send(Started)
        deliver(fixture, available) { copy(phase = LaunchPhase.DataAvailable, legacyData = LegacyDataState.ABSENT) }

        // When
        choose(isAllowed = false, TelemetryConsent.DENIED)

        // Then
        assertEquals(TelemetryConsent.DENIED, PreferencesCodec(fixture.storage).read().telemetryConsent)
        assertEquals(listOf(TelemetryConsent.DENIED), fixture.telemetryCollector.applied)
    }

    /** 驗證選過之後，同意頁還沒消失時的第二次點選不處理 */
    @Test
    fun send_已經選過_忽略第二次選擇() = fixture.test {
        // Given
        send(Started)
        choose(isAllowed = false, TelemetryConsent.DENIED)

        // When
        send(AppSessionIntent.TelemetryConsentChosen(isAllowed = true))

        // Then
        assertEquals(TelemetryConsent.DENIED, PreferencesCodec(fixture.storage).read().telemetryConsent)
        assertEquals(listOf(TelemetryConsent.DENIED), fixture.telemetryCollector.applied)
    }

    // spectra-scenario: telemetry-transparency / A choice that was not saved is asked again
    /** 驗證選擇沒有保存時回到還沒選擇，不要求平台收集，可以再選一次 */
    @Test
    fun send_選擇沒有保存_再問一次() = fixture.test {
        // Given
        send(Started)
        fixture.storage.failingWriteCount = 1

        // When
        send(AppSessionIntent.TelemetryConsentChosen(isAllowed = true)) {
            copy(telemetryConsent = TelemetryConsent.GRANTED)
        }

        // Then
        receive(TelemetryConsentSaveFailed) { copy(telemetryConsent = TelemetryConsent.UNDECIDED) }
        expectFault(StoreFaultKind.EFFECT_FAILED)
        assertEquals(emptyList(), fixture.telemetryCollector.applied)
        choose(isAllowed = true, TelemetryConsent.GRANTED)
    }

    // spectra-scenario: telemetry-transparency / Changing the choice in settings applies at once
    /** 驗證設定頁改變選擇時依保存的順序交給平台，其他設定改變時不重複套用 */
    @Test
    fun send_設定頁改變選擇_依序套用() = fixture.test {
        // Given
        send(Started)
        choose(isAllowed = true, TelemetryConsent.GRANTED)

        // When / Then
        fixture.repository.update { it.copy(defaultCurrencyCode = "JPY") }
        fixture.repository.update { it.copy(telemetryConsent = TelemetryConsent.DENIED) }
        receive(TelemetryConsentChanged(TelemetryConsent.DENIED)) { copy(telemetryConsent = TelemetryConsent.DENIED) }
        fixture.repository.update { it.copy(telemetryConsent = TelemetryConsent.GRANTED) }
        receive(TelemetryConsentChanged(TelemetryConsent.GRANTED)) {
            copy(telemetryConsent = TelemetryConsent.GRANTED)
        }
        assertEquals(
            listOf(TelemetryConsent.GRANTED, TelemetryConsent.DENIED, TelemetryConsent.GRANTED),
            fixture.telemetryCollector.applied,
        )
    }

    /** 驗證平台套用失敗時記錄錯誤，之後的改變照常套用 */
    @Test
    fun send_平台套用失敗_記錄錯誤並繼續接收() = fixture.test {
        // Given
        send(Started)
        fixture.telemetryCollector.isFailing = true

        // When
        choose(isAllowed = true, TelemetryConsent.GRANTED)

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED)
        fixture.telemetryCollector.isFailing = false
        fixture.repository.update { it.copy(telemetryConsent = TelemetryConsent.DENIED) }
        receive(TelemetryConsentChanged(TelemetryConsent.DENIED)) { copy(telemetryConsent = TelemetryConsent.DENIED) }
        assertEquals(listOf(TelemetryConsent.GRANTED, TelemetryConsent.DENIED), fixture.telemetryCollector.applied)
    }

    /**
     * 在同意頁選擇，並說明保存與訂閱各回報一次
     *
     * @param isAllowed 是否同意
     * @param expected 預期的選擇
     */
    private fun SessionTester.choose(isAllowed: Boolean, expected: TelemetryConsent) {
        send(AppSessionIntent.TelemetryConsentChosen(isAllowed)) { copy(telemetryConsent = expected) }
        receive(TelemetryConsentChanged(expected))
        receive(TelemetryConsentChanged(expected))
    }
}
