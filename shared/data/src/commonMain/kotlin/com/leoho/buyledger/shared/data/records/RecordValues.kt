package com.leoho.buyledger.shared.data.records

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.RawValueEnum
import com.leoho.buyledger.shared.coremodel.enumFromRawValue
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceFailureException

/**
 * 一筆紀錄的值與資料表欄位之間的轉換
 *
 * 不寫成 SQLDelight 的 column adapter：它不知道自己在哪一筆紀錄，失敗時說不出是哪一筆
 *
 * @param entity 資料表
 * @param identifier 紀錄的編號或名稱
 */
internal class RecordValues(private val entity: String, private val identifier: String) {

    /** 讀取金額、費率或比例 */
    fun decimal(field: String, text: String): BigDecimal =
        CanonicalDecimal.parse(text) ?: throw corruption(field)

    /** 讀取列舉 */
    inline fun <reified T> rawValue(field: String, text: String): T where T : Enum<T>, T : RawValueEnum =
        enumFromRawValue<T>(text).getOrElse { throw corruption(field) }

    /** 讀取整數，超出 32 位元的範圍時不截斷 */
    fun int(field: String, value: Long): Int {
        if (value !in Int.MIN_VALUE..Int.MAX_VALUE) throw corruption(field)
        return value.toInt()
    }

    /** 寫入金額、費率或比例；位數超過能讀回的範圍時中止寫入 */
    fun storedDecimal(field: String, value: BigDecimal): String {
        val text = CanonicalDecimal.format(value)
        if (CanonicalDecimal.parse(text) == null) {
            throw PersistenceFailureException(PersistenceFailure.UnstorableValue(entity, identifier, field))
        }
        return text
    }

    fun corruption(field: String) =
        PersistenceFailureException(PersistenceFailure.DataCorruption(entity, identifier, field))
}
