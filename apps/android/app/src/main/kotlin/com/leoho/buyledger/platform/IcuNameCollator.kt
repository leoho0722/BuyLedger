package com.leoho.buyledger.platform

import android.icu.text.Collator
import android.icu.text.RuleBasedCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import java.util.Locale

/**
 * 以系統的 ICU 規則排序名稱：連續的數字依數值比較，大小寫只在其他都相同時決定先後，小寫在前
 *
 * 英數名稱的順序和 iOS 相同；中文依 [locale] 的規則，和 iOS 不一定相同
 *
 * @property locale 讀取排序使用的語言；每次比較都會呼叫，不可等待
 */
class IcuNameCollator(private val locale: () -> Locale) : NameCollator {

    /** 最近一次使用的語言與它的排序規則；兩個欄位一起換，其他執行緒不會讀到配錯的組合 */
    @Volatile
    private var current: LocalizedCollator? = null

    /**
     * 比較兩個名稱
     *
     * @param lhs 第一個名稱
     * @param rhs 第二個名稱
     * @return [lhs] 在前時為負數，在後時為正數；只有兩個名稱完全相同時為 0
     */
    override fun compare(lhs: String, rhs: String): Int {
        val order = collator().compare(lhs, rhs)
        // 規則視為相同的不同名稱 (例如字母與重音分開寫) 仍要有固定的先後
        return if (order != 0) order else compareCodePoints(lhs, rhs)
    }

    /**
     * 目前語言的排序規則，語言沒有改變時沿用上一次的
     *
     * @return 已經凍結、可以從任何執行緒使用的排序規則
     */
    private fun collator(): RuleBasedCollator {
        val requested = locale()
        val existing = current
        if (existing != null && existing.locale == requested) return existing.collator
        return makeCollator(requested).also { current = LocalizedCollator(requested, it) }
    }

    /**
     * 建立一個語言的排序規則
     *
     * @param locale 要使用的語言
     * @return 已經凍結的排序規則
     */
    private fun makeCollator(locale: Locale): RuleBasedCollator =
        (Collator.getInstance(locale) as RuleBasedCollator).apply {
            setNumericCollation(true)
            setStrength(Collator.TERTIARY)
            setLowerCaseFirst(true)
            // 凍結之後才能讓多個執行緒同時使用
            freeze()
        }

    /**
     * 一個語言與它的排序規則
     *
     * @property locale 語言
     * @property collator 已經凍結的排序規則
     */
    private class LocalizedCollator(val locale: Locale, val collator: RuleBasedCollator)
}
