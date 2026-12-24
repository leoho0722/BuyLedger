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

/**
 * 一種紀錄的筆數與 checksum
 *
 * @property entity 紀錄的種類名稱
 * @property recordCount 這一種紀錄的筆數
 * @property checksum 這一種紀錄的 checksum
 */
public data class ImportSourceEntity(
    val entity: String,
    val recordCount: Int,
    val checksum: String,
)

/**
 * 一筆紀錄的雜湊；同一種紀錄依 [key] 的碼點順序排列
 *
 * @property entity 紀錄的種類名稱
 * @property key 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
 * @property sha256 這一筆在資料集中那一行的 SHA-256，不含換行
 */
public data class ImportSourceRecord(
    val entity: String,
    val key: String,
    val sha256: String,
)
