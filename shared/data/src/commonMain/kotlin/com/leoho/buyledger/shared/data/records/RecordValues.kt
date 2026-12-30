package com.leoho.buyledger.shared.data.records

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.StoredValueEnum
import com.leoho.buyledger.shared.coremodel.enumFromStoredValue
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceFailureException
import kotlin.time.Instant

/**
 * 一筆紀錄的值與資料表欄位之間的轉換
 *
 * 不寫成 SQLDelight 的 column adapter：它不知道自己在哪一筆紀錄，失敗時說不出是哪一筆
 *
 * @property entity 資料表
 * @property identifier 紀錄的編號或名稱
 */
internal class RecordValues(private val entity: String, private val identifier: String) {

    /**
     * 讀取金額、費率或比例
     *
     * @param field 欄位名稱，讀不懂時寫進失敗原因
     * @param text 保存的十進位字串
     * @return [text] 的數值
     * @throws PersistenceFailureException [CanonicalDecimal.parse] 讀不懂 [text] 時
     *     ([PersistenceFailure.DataCorruption])
     */
    fun decimal(field: String, text: String): BigDecimal = CanonicalDecimal.parse(text) ?: throw corruption(field)

    /**
     * 讀取列舉
     *
     * @param T 列舉型別
     * @param field 欄位名稱，讀不懂時寫進失敗原因
     * @param text 保存值
     * @return 保存值是 [text] 的列舉項目
     * @throws PersistenceFailureException [T] 沒有這個保存值時 ([PersistenceFailure.DataCorruption])
     */
    inline fun <reified T> storedValue(field: String, text: String): T where T : Enum<T>, T : StoredValueEnum =
        enumFromStoredValue<T>(text).getOrElse { throw corruption(field) }

    /**
     * 讀取整數，超出 32 位元的範圍時不截斷
     *
     * @param field 欄位名稱，讀不懂時寫進失敗原因
     * @param value 資料表裡的整數
     * @return 和 [value] 相同的 [Int]
     * @throws PersistenceFailureException [value] 超出 32 位元的範圍時 ([PersistenceFailure.DataCorruption])
     */
    fun int(field: String, value: Long): Int {
        if (value !in Int.MIN_VALUE..Int.MAX_VALUE) throw corruption(field)
        return value.toInt()
    }

    /**
     * 轉成寫入資料表的金額、費率或比例字串
     *
     * @param field 欄位名稱，超出範圍時寫進失敗原因
     * @param value 要保存的數值
     * @return 正規化十進位字串
     * @throws PersistenceFailureException 位數超過能讀回的範圍時中止寫入 ([PersistenceFailure.UnstorableValue])
     */
    fun storedDecimal(field: String, value: BigDecimal): String {
        val text = CanonicalDecimal.format(value)
        if (CanonicalDecimal.parse(text) == null) {
            throw PersistenceFailureException(PersistenceFailure.UnstorableValue(entity, identifier, field))
        }
        return text
    }

    /**
     * 建立欄位讀不懂的例外，由呼叫端丟出
     *
     * @param field 讀不懂的欄位
     * @return 帶有 [PersistenceFailure.DataCorruption] 的例外
     */
    fun corruption(field: String) =
        PersistenceFailureException(PersistenceFailure.DataCorruption(entity, identifier, field))
}

/**
 * 比對兩個日期，資料表只保存到毫秒
 *
 * @param first 其中一個日期
 * @param second 另一個日期
 * @return 兩者都沒有，或相差不到 1 毫秒時為 `true`
 */
internal fun isSameDate(first: Instant?, second: Instant?): Boolean = if (first == null || second == null) {
    first == second
} else {
    (first - second).absoluteValue.inWholeMilliseconds == 0L
}
