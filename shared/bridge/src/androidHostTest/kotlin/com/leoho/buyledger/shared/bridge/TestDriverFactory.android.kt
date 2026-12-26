package com.leoho.buyledger.shared.bridge

import android.content.ContextWrapper
import com.leoho.buyledger.shared.data.AndroidDriverFactory
import com.leoho.buyledger.shared.data.DriverFactory

/**
 * 資料庫不開啟，context 用不到
 *
 * @return Android 的 [DriverFactory]
 */
internal actual fun makeUnopenedDriverFactory(): DriverFactory = AndroidDriverFactory(ContextWrapper(null))
