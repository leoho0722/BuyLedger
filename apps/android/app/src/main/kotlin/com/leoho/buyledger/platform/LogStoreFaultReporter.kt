package com.leoho.buyledger.platform

import android.util.Log
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter

/** 把共用畫面 Store 的錯誤寫進系統 log；內容只有種類與類別、函式名稱，不含使用者資料 */
class LogStoreFaultReporter : StoreFaultReporter {

    /**
     * 記錄一個錯誤；代表程式寫錯的種類記為錯誤，正常使用也會發生的記為警告
     *
     * @param kind 錯誤的種類
     * @param detail reducer 的類別名稱，加上函式名稱、識別鍵或失敗的種類
     */
    override fun report(kind: StoreFaultKind, detail: String) {
        val message = "$kind：$detail"
        if (kind.isProgrammingError) Log.e(TAG, message) else Log.w(TAG, message)
    }

    /** 寫入 log 使用的常數 */
    private companion object {

        /** 系統 log 的標籤 */
        const val TAG = "SharedStore"
    }
}
