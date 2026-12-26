package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText

/** 提示最多列出的商品明細筆數 */
private const val MAX_PROMPT_ITEMS: Int = 200

/**
 * 組出給模型的 AI 摘要提示
 *
 * @param orders 目前列出的訂單，依清單順序
 * @param selectedCategories 目前篩選的類別
 * @param nameCollator 名稱的排序規則
 * @return 提示的完整內容
 */
internal fun summaryPrompt(
    orders: List<LedgerOrder>,
    selectedCategories: Set<String>,
    nameCollator: NameCollator,
): String {
    val categoryNames = selectedCategories.sortedWith(LookupNameOrdering(nameCollator))
    val categoryScope = if (categoryNames.isEmpty()) {
        "(涵蓋目前列表所有類別)"
    } else {
        "(已篩選類別：${categoryNames.joinToString("、")})"
    }
    return buildString {
        append("你是個人代購 App 的分析助理。以下是目前訂單列表的商品明細")
        append(categoryScope)
        append("，每行格式為「- [類別] 商品名稱 x數量 @ 單價 幣別」：\n\n")
        append(itemsDigest(orders))
        append("\n\n請用正體中文、以 Markdown 格式總結這些商品明細，內容包含：\n")
        append("- 一個 `##` 層級的標題\n")
        append("- 各品項的品名以及購買的總數量 (如果品名有編號的話，請照編號排序；如果沒有編號的話，請照字母順序排序)\n\n")
        append("請以條列與粗體強調重點，全文控制在約 200–300 字。只根據上面提供的資料作答，不要杜撰未出現的商品、數字或結論。")
    }
}

/**
 * 列出前 [MAX_PROMPT_ITEMS] 筆商品明細
 *
 * @param orders 目前列出的訂單
 * @return 每行一項的明細；超過上限時結尾註明沒有列出的筆數
 */
private fun itemsDigest(orders: List<LedgerOrder>): String {
    val lines = orders.asSequence()
        .flatMap { order ->
            val categoryNames = order.categories.map { it.trimmedWhitespace() }.filter { it.isNotEmpty() }
            val categoryTag = if (categoryNames.isEmpty()) "未分類" else categoryNames.joinToString("、")
            val currency = order.currency.storedValue
            order.items.asSequence().map { item ->
                val name = item.name.trimmedWhitespace().ifEmpty { "未命名商品" }
                "- [$categoryTag] $name x${item.quantity} @ ${item.unitPrice.toCanonicalText()} $currency"
            }
        }
        .take(MAX_PROMPT_ITEMS)
        .toList()
    if (lines.isEmpty()) return "(目前列表沒有任何商品明細)"

    val omitted = orders.sumOf { it.items.size } - lines.size
    val digest = lines.joinToString("\n")
    return if (omitted > 0) "$digest\n…(其餘 $omitted 個品項未列出)" else digest
}
