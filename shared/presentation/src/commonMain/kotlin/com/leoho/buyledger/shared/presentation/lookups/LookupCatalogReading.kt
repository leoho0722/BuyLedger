package com.leoho.buyledger.shared.presentation.lookups

import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.faultCode

/**
 * 為表單讀取目前的主檔，[kinds] 有讀取失敗的種類時記錄下來
 *
 * @param I 意圖的型別
 * @param edits 主檔的寫入介面，讀到的是佇列中的寫入都完成後的內容
 * @param kinds 表單用到的種類，其他種類讀取失敗時不記錄
 * @return 讀到的主檔與失敗的種類
 */
internal suspend fun <I : Any> EffectScope<I>.fetchCurrentCatalog(
    edits: LookupEdits,
    kinds: List<LookupCatalogKind>,
): LookupCatalogReadResult {
    val result = edits.fetchCurrentCatalog()
    result.failureCodes(kinds).forEach { reportLoadFailure(it) }
    return result
}

/**
 * [kinds] 之中讀取失敗的種類，寫成紀錄用的文字
 *
 * 只寫種類與失敗的代碼，失敗的內容可能帶有名稱
 *
 * @param kinds 畫面用到的種類
 * @return 每個失敗的種類一筆，依 [kinds] 的順序
 */
internal fun LookupCatalogReadResult.failureCodes(kinds: List<LookupCatalogKind>): List<String> =
    kinds.mapNotNull { kind -> failures[kind]?.let { "$kind，${it.faultCode}" } }
