package com.leoho.buyledger.launch

import kotlin.time.Clock
import kotlin.time.Instant

/**
 * 由測試決定現在時間的時鐘
 *
 * @property current 現在的時間
 */
class TestClock(var current: Instant) : Clock {

    /**
     * 讀取測試設定的時間
     *
     * @return [current]
     */
    override fun now(): Instant = current
}
