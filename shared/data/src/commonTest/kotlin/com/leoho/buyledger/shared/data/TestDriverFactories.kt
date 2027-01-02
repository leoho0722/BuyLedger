package com.leoho.buyledger.shared.data

/**
 * 建立讀寫真實檔案的連線工廠，由各平台實作
 *
 * @return 讀寫 [LedgerStorageLocation] 所指檔案的 [DriverFactory]
 */
internal expect fun fileDriverFactory(): DriverFactory

/**
 * 建立只存在記憶體的連線工廠，由各平台實作
 *
 * @return 不使用傳入位置的 [DriverFactory]，每次開啟都是新的空資料庫
 */
internal expect fun memoryDriverFactory(): DriverFactory
