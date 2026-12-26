package com.leoho.buyledger.shared.coremodel

import kotlin.enums.enumEntries

/** 以字串保存的列舉 */
public interface StoredValueEnum {

    /** 寫進資料庫與對照資料的字串，和 Swift 列舉的 raw value 相同；改動會讓既有資料讀不回來 */
    public val storedValue: String
}

/**
 * 讀到程式不認得的列舉保存值
 *
 * @property typeName 列舉的名稱
 * @property storedValue 讀到的字串
 */
public class UnknownStoredValueException(
    public val typeName: String,
    public val storedValue: String,
) : IllegalArgumentException("$typeName 沒有保存值「$storedValue」")

/**
 * 依保存值找出列舉
 *
 * 找不到時由呼叫端決定怎麼處理，不改用預設的列舉
 *
 * @param T 要找的列舉型別
 * @param storedValue 保存值
 * @return 對應的列舉項目；沒有這個保存值時是帶有 [UnknownStoredValueException] 的失敗
 */
public inline fun <reified T> enumFromStoredValue(storedValue: String): Result<T>
    where T : Enum<T>, T : StoredValueEnum {
    val entry = enumEntries<T>().firstOrNull { it.storedValue == storedValue }
        ?: return Result.failure(UnknownStoredValueException(T::class.simpleName.orEmpty(), storedValue))
    return Result.success(entry)
}
