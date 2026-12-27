package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.checksum.lines

/**
 * 某一刻的帳本內容，讀出之後不隨資料庫改變；只在記憶體中，不需要釋放
 *
 * @property dataset 讀出的全部紀錄
 */
public class LedgerSnapshot internal constructor(internal val dataset: LedgerDataset) {

    /** 資料集的每一行，以紀錄的種類與鍵分組，第一次使用時建立 */
    private val linesByRecord by lazy { dataset.lines().groupBy { it.entity to it.key } }

    /** 訂單的筆數 */
    public val orderCount: Int
        get() = dataset.orders.size

    /**
     * 鍵相同的每一筆紀錄的逐欄位雜湊，用來找出兩邊哪些欄位不同
     *
     * @param entity 紀錄的種類，寫法同 [RawRecordHash.entity]
     * @param key 紀錄的鍵，寫法同 [RawRecordHash.key]
     * @return 每一筆紀錄一個元素；不認得 [entity]，或沒有這個鍵的紀錄時是空清單
     */
    public fun fieldHashes(entity: String, key: String): List<RawRecordFields> {
        val datasetEntity = DatasetEntity.entries.firstOrNull { it.storedValue == entity } ?: return emptyList()
        return linesByRecord[datasetEntity to key].orEmpty().map { line ->
            RawRecordFields(line.fields.hashes().map { (name, hash) -> RawFieldHash(name, hash) })
        }
    }
}

/**
 * 一筆紀錄的逐欄位雜湊
 *
 * @property fields 依序列化的固定順序
 */
public data class RawRecordFields(val fields: List<RawFieldHash>)

/**
 * 一個欄位的雜湊
 *
 * @property name 欄位名稱
 * @property sha256 欄位的值在資料集中那一段 JSON 的 SHA-256
 */
public data class RawFieldHash(val name: String, val sha256: String)
