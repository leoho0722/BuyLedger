package com.leoho.buyledger.shared.coremodel

/**
 * 費用金額的尾數處理方式，由 [LedgerDecimal.rounded] 套用
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class FeeRounding(override val storedValue: String) : StoredValueEnum {

    /** 不處理尾數，保留小數 */
    UNROUNDED("unrounded"),

    /** 無條件進位到整數；負數往零的方向 */
    ROUND_UP("roundUp"),

    /** 四捨五入到整數；剛好一半時遠離零 */
    ROUND_HALF_UP("roundHalfUp"),

    /** 無條件捨去到整數；負數遠離零的方向 */
    ROUND_DOWN("roundDown"),
}
