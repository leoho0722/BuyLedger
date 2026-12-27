package com.leoho.buyledger.shared.capabilities

import kotlin.time.Clock
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Instant
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.currentTime

/**
 * 跟著測試的虛擬時間前進的時鐘
 *
 * @property scope 提供虛擬時間的測試
 */
internal class VirtualClock(private val scope: TestScope) : Clock {

    /** 使用者調整裝置時鐘的量，負值是往回調 */
    var adjustment: Duration = Duration.ZERO

    /**
     * 現在時間
     *
     * @return 固定的起點加上虛擬時間與 [adjustment]
     */
    @OptIn(ExperimentalCoroutinesApi::class)
    override fun now(): Instant =
        Instant.fromEpochSeconds(1_800_000_000) + scope.currentTime.milliseconds + adjustment
}
