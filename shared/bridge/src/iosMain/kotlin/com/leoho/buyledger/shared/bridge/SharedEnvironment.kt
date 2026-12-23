package com.leoho.buyledger.shared.bridge

import kotlin.time.Clock
import org.koin.core.Koin

/** 一組獨立的共用物件，由 `makeSharedEnvironment` 建立，供測試使用 */
public class SharedEnvironment internal constructor(private val koin: Koin) {

    /** 這個環境的時鐘 */
    public fun clock(): Clock = koin.get()
}
