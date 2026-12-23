package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotEquals
import org.koin.mp.KoinPlatform

/** Swift 入口函式的單元測試；全域容器在同一個行程只能建立一次，相關斷言都放在同一個測試 */
class SharedEntryPointsTest {

    // spectra-scenario: kmp-shared-module / Calling the entry function twice
    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    /** 驗證第二次呼叫回傳失敗結果、全域容器仍可取用而且含有 iOS 的綁定，獨立環境也不影響它 */
    @Test
    fun initKoin_呼叫兩次_第二次回傳已建立而且容器仍可使用() {
        // Given
        val fixedMillis = 1_700_000_000_000L

        // When
        val results = listOf(initKoin(), initKoin())
        val environment = makeSharedEnvironment(clockEpochMillis = fixedMillis)

        // Then
        assertEquals(listOf(SharedStartResult.STARTED, SharedStartResult.ALREADY_STARTED), results)
        assertEquals(fixedMillis, environment.clock().now().toEpochMilliseconds())
        assertNotEquals(fixedMillis, sharedClock().now().toEpochMilliseconds())
        assertIs<LocalizedStandardNameCollator>(KoinPlatform.getKoin().get<NameCollator>())
    }

    // spectra-scenario: kmp-shared-module / A shared function needs the current time
    /** 驗證兩個獨立環境各自回傳自己的時間 */
    @Test
    fun makeSharedEnvironment_不同的固定時間_各自回傳自己的時間() {
        // Given
        val first = makeSharedEnvironment(clockEpochMillis = 1_000L)
        val second = makeSharedEnvironment(clockEpochMillis = 2_000L)

        // When
        val times = listOf(first, second).map { it.clock().now().toEpochMilliseconds() }

        // Then
        assertEquals(listOf(1_000L, 2_000L), times)
    }
}
