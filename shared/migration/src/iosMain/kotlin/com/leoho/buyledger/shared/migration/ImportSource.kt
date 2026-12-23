package com.leoho.buyledger.shared.migration

/**
 * 平台對實際交付的內容計算的 checksum，匯入之後和共用資料庫的內容比對
 *
 * 種類、編號與 checksum 的定義和 `:data` 的 `DatasetReport` 相同
 *
 * @property checksum 整個帳本的 checksum
 * @property entities 每一種紀錄的筆數與 checksum
 * @property records 每一筆紀錄的雜湊
 */
public data class ImportSource(
    val checksum: String,
    val entities: List<ImportSourceEntity>,
    val records: List<ImportSourceRecord>,
)

/** 一種紀錄的筆數與 checksum */
public data class ImportSourceEntity(
    val entity: String,
    val recordCount: Int,
    val checksum: String,
)

/** 一筆紀錄的雜湊；同一種紀錄依 [key] 的碼點順序排列 */
public data class ImportSourceRecord(
    val entity: String,
    val key: String,
    val sha256: String,
)
