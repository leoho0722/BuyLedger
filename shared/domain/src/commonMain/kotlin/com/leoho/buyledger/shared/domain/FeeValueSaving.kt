package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.LedgerDecimal

/**
 * 保存的費用數值在主檔表單輸入欄裡的寫法：比例是百分比 (5 是 5%)，固定金額是新台幣金額
 *
 * @param storedValue 保存的值，比例是小數
 * @return 輸入欄的值，不捨入
 */
public fun FeeCalculation.editorValue(storedValue: BigDecimal): BigDecimal = when (this) {
    FeeCalculation.RATE -> LedgerDecimal.percentFromFraction(storedValue)
    FeeCalculation.FIXED_AMOUNT -> storedValue
}

/**
 * 主檔表單儲存時要保存的費用數值
 *
 * 固定金額原樣保存。比例的輸入值和開啟表單時顯示的百分比相同時沿用原值，所以超過百分比兩位小數的既有費率不會因儲存而改變；
 * 其他情況把百分比捨入到兩位小數 (中點遠離零) 再換成小數。允許的範圍要用回傳值判斷
 *
 * @param inputValue 輸入欄目前的值，比例是百分比
 * @param openedValue 開啟表單時這一筆保存的比例；新加入的費用、原本不是比例時是 `null`
 * @return 要保存的值，比例是小數
 */
public fun FeeCalculation.savedValue(inputValue: BigDecimal, openedValue: BigDecimal?): BigDecimal = when (this) {
    FeeCalculation.FIXED_AMOUNT -> inputValue

    FeeCalculation.RATE ->
        openedValue?.takeIf { editorValue(it) == inputValue } ?: LedgerDecimal.rateFromPercent(inputValue)
}
