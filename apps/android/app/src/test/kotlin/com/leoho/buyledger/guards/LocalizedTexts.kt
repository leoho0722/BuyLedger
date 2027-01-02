package com.leoho.buyledger.guards

import org.w3c.dom.Element
import org.w3c.dom.NodeList
import java.io.File
import java.io.InputStream
import javax.xml.parsers.DocumentBuilderFactory

/** 正體中文的字串資源，單元測試的工作目錄是模組的目錄 */
internal val traditionalChineseResources = File("src/main/res/values/strings.xml")

/** 英文的字串資源 */
internal val englishResources = File("src/main/res/values-en/strings.xml")

/**
 * 字串資源的一則文字
 *
 * @property name 資源名稱；複數資源的每個數量各是一則，名稱後面加上數量，例如 `orders_count (one)`
 * @property text 文字的內容
 */
internal class LocalizedText(val name: String, val text: String) {

    /** 文字裡的變數，依出現的順序 */
    private val variables = variablePattern.findAll(text).map { it.value }.toList()

    /** 每個變數的位置與型別，不分順序；兩種語言要相同 */
    val variableKinds: Set<String> = variables.toSet()

    /** 以 `%d` 帶入的變數，寫成資源名稱與位置，例如 `orders_count:1`；沒有寫位置時依出現的順序 */
    val integerVariables: Set<String> = variables
        .withIndex()
        .filter { (_, variable) -> variable.endsWith('d') }
        .map { (index, variable) ->
            val position = variable.substringBefore('$', missingDelimiterValue = "%${index + 1}").drop(1)
            "${name.substringBefore(" (")}:$position"
        }.toSet()

    /** 違反的規則，沒有時是空的 */
    val problems: List<String> = buildList {
        if ('%' in variablePattern.replace(text, "")) add("$name 寫死百分比，改收格式化後的文字：$text")
        if (variables.size > 1 && variables.any { '$' !in it }) add("$name 有兩個以上的變數，每個都要有位置：$text")
    }
}

/** 字串資源的變數，例如 `%1$s` 與沒有位置的 `%d` */
private val variablePattern = Regex("""%(?:\d+\$)?[sdf]""")

/**
 * 讀出一份字串資源的全部文字
 *
 * @param input `strings.xml` 的內容，讀完後關閉
 * @return 依檔案順序的文字
 */
internal fun readLocalizedTexts(input: InputStream): List<LocalizedText> {
    val root = input.use { DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(it) }.documentElement
    val strings = root
        .getElementsByTagName("string")
        .elements()
        .map { LocalizedText(it.getAttribute("name"), it.textContent) }
    val plurals = root.getElementsByTagName("plurals").elements().flatMap { resource ->
        resource.getElementsByTagName("item").elements().map { item ->
            LocalizedText("${resource.getAttribute("name")} (${item.getAttribute("quantity")})", item.textContent)
        }
    }
    return strings + plurals
}

/**
 * 找出和另一種語言的變數不同的文字；缺少的翻譯由 Lint 檢查
 *
 * @receiver 翻譯的文字
 * @param base 原文的文字；翻譯的數量比原文多時和 `other` 比較
 * @return 每個不同的說明
 */
internal fun List<LocalizedText>.variableDifferences(base: List<LocalizedText>): List<String> {
    val kinds = base.associate { it.name to it.variableKinds }
    return mapNotNull { text ->
        val expected = kinds[text.name] ?: kinds["${text.name.substringBefore(" (")} (other)"] ?: return@mapNotNull null
        if (text.variableKinds == expected) null else "${text.name} 的變數和原文不同：${text.text}"
    }
}

/**
 * 把節點清單轉成元素
 *
 * @receiver 只包含元素的節點清單
 * @return 依文件順序的元素
 */
private fun NodeList.elements(): List<Element> = List(length) { item(it) as Element }
