package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.NativeDriverFactory

/**
 * iOS 的連線工廠
 *
 * @return iOS 的 [DriverFactory]
 */
internal actual fun makeUnopenedDriverFactory(): DriverFactory = NativeDriverFactory()
