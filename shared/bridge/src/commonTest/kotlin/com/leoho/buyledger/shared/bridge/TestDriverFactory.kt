package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.DriverFactory

/**
 * 不開啟資料庫的測試使用的連線工廠，由各平台實作
 *
 * @return 平台的 [DriverFactory]
 */
internal expect fun makeUnopenedDriverFactory(): DriverFactory
