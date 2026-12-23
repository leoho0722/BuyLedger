package com.leoho.buyledger.shared.data

/** 讀寫真實檔案的連線 */
internal expect fun fileDriverFactory(): DriverFactory

/** 只存在記憶體的連線；每次開啟都是新的空資料庫 */
internal expect fun memoryDriverFactory(): DriverFactory
