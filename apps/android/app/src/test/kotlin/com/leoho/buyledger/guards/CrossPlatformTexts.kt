package com.leoho.buyledger.guards

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File

/** iOS 的 String Catalog，單元測試的工作目錄是模組的目錄 */
internal val iosStringCatalog = File("../../ios/BuyLedger/Resources/Localizable.xcstrings")

/** 一則文字依數量分開的內容，鍵是 `one` 等數量；沒有分數量的文字只有 `other` */
internal typealias QuantityTexts = Map<String, String>

/** 其他數量沒有自己的文字時，兩個平台都顯示這個數量的文字 */
private const val DEFAULT_QUANTITY = "other"

/** iOS 鍵名裡兩個單字的分界，例如 `addOrder` 的 `d` 與 `O` 之間 */
private val wordBoundary = Regex("(?<=[a-z0-9])(?=[A-Z])")

/** 兩個平台的變數，例如 `%1$s`、`%lld` 與 `%2$@`；第一組是位置 */
private val platformVariable = Regex("""%(?:(\d+)\$)?(?:[@fs]|l{0,2}d)""")

/** iOS 句子裡另外依數量分開的部分，例如 `%#@orders@`；第一組是名稱 */
private val iosSubstitution = Regex("""%#@([^@]+)@""")

/** Android 字串資源的跳脫字元，例如 `\'`、`\n` 與 `\u00A0`；第一組是字碼，第二組是單一字元 */
private val resourceEscape = Regex("""\\(?:u([0-9A-Fa-f]{4})|(.))""")

/**
 * 兩個平台顯示不同的一則文字
 *
 * @property language 語言，寫法和 String Catalog 相同，例如 `zh-Hant`
 * @property name Android 的資源名稱
 * @property quantity 數量；沒有分數量的文字是 `other`
 * @property android Android 的文字；沒有這個數量時為 `null`
 * @property ios iOS 的文字；沒有這個數量或這種語言時為 `null`
 */
internal data class TextDifference(
    val language: String,
    val name: String,
    val quantity: String,
    val android: String?,
    val ios: String?,
) {

    /** 失敗訊息的一行，例如 `en orders_count (one)：Android「%1$s order」，iOS 沒有` */
    override fun toString(): String {
        val (androidText, iosText) = listOf(android, ios).map { text -> text?.let { "「$it」" } ?: " 沒有" }
        return "$language $name ($quantity)：Android$androidText，iOS$iosText"
    }
}

/**
 * 刻意和 iOS 不同的一則文字
 *
 * @property language 語言，寫法和 String Catalog 相同
 * @property name Android 的資源名稱
 * @property quantity 數量；沒有分數量的文字是 `other`
 * @property ios 決定不同時 iOS 的文字，沒有時為 `null`；iOS 之後改了文字，這個例外就不再適用
 * @property reason 不和 iOS 相同的理由，不可空白
 */
internal data class TextAllowance(
    val language: String,
    val name: String,
    val quantity: String,
    val ios: String?,
    val reason: String,
) {

    init {
        require(reason.isNotBlank()) { "$name 的例外沒有寫理由" }
    }

    /**
     * 判斷是否涵蓋找到的差異
     *
     * @param difference 找到的差異
     * @return 是同一則文字，而且 iOS 的文字和決定時相同
     */
    fun covers(difference: TextDifference): Boolean =
        language == difference.language && name == difference.name && quantity == difference.quantity &&
            ios == difference.ios
}

/**
 * 讀出 String Catalog 裡一種語言的文字
 *
 * @param catalog `.xcstrings` 的內容
 * @param language 語言，例如 `zh-Hant`
 * @return 以 Android 的資源名稱為鍵的全部文字；這種語言沒有翻譯的，內容是空的
 */
internal fun readStringCatalog(catalog: String, language: String): Map<String, QuantityTexts> =
    Json.parseToJsonElement(catalog).jsonObject.getValue("strings").jsonObject.entries.associate { (key, entry) ->
        val localization = entry.jsonObject["localizations"]
            ?.jsonObject
            ?.get(language)
            ?.jsonObject
        resourceName(key) to localization?.quantityTexts().orEmpty()
    }

/**
 * 把字串資源整理成和 [readStringCatalog] 相同的形式，跳脫字元換成實際顯示的字元
 *
 * @receiver 一種語言的全部文字
 * @return 以資源名稱為鍵的文字
 */
internal fun List<LocalizedText>.byQuantity(): Map<String, QuantityTexts> =
    groupBy { it.name.substringBefore(" (") }.mapValues { (_, texts) ->
        texts.associate { text ->
            text.name.substringAfter(" (", DEFAULT_QUANTITY).removeSuffix(")") to text.text.unescaped()
        }
    }

/**
 * 找出兩個平台同名但內容不同的文字；只有一個平台有的名稱不比對
 *
 * 變數只比對位置：同一個筆數在 iOS 以 `%lld` 帶入，在 Android 以 `%s` 帶入格式化後的文字
 *
 * @param language 比對的語言，寫進結果
 * @param android Android 的文字
 * @param ios iOS 的文字
 * @return 每個不同的數量各一項，只有一個平台有的數量也算
 */
internal fun textDifferences(
    language: String,
    android: Map<String, QuantityTexts>,
    ios: Map<String, QuantityTexts>,
): List<TextDifference> = android.flatMap { (name, androidTexts) ->
    val iosTexts = ios[name] ?: return@flatMap emptyList()
    (androidTexts.keys + iosTexts.keys)
        .filter { androidTexts[it]?.withPositionsOnly() != iosTexts[it]?.withPositionsOnly() }
        .map { TextDifference(language, name, it, androidTexts[it], iosTexts[it]) }
}

/**
 * 找出每種語言的文字都和 iOS 某一則相同、名稱卻不同的資源；名稱不同時 [textDifferences] 不會比對它
 *
 * @param android 每種語言的 Android 文字
 * @param ios 每種語言的 iOS 文字
 * @return 目前的名稱與應該使用的名稱，例如 `loading → common_action_label_loading`
 */
internal fun misnamedResources(
    android: Map<String, Map<String, QuantityTexts>>,
    ios: Map<String, Map<String, QuantityTexts>>,
): List<String> {
    val iosNames = ios.values.flatMap { it.keys }.distinct()
    val iosNameByTexts = iosNames.associateBy { ios.defaultTexts(android.keys, it) }
    return android.values.flatMap { it.keys }.distinct().filterNot { it in iosNames }.mapNotNull { name ->
        iosNameByTexts[android.defaultTexts(android.keys, name)]?.let { "$name → $it" }
    }
}

/**
 * 一則文字在每種語言的內容
 *
 * @receiver 每種語言的全部文字
 * @param languages 要取的語言
 * @param name 資源名稱
 * @return 依 [languages] 的順序，變數只留位置；沒有這種語言時為 `null`
 */
private fun Map<String, Map<String, QuantityTexts>>.defaultTexts(languages: Set<String>, name: String): List<String?> =
    languages.map { get(it)?.get(name)?.get(DEFAULT_QUANTITY)?.withPositionsOnly() }

/**
 * 把 iOS 的鍵換成 Android 的資源名稱
 *
 * @param key 例如 `orders.edit.label.addOrder`
 * @return 例如 `orders_edit_label_add_order`
 */
private fun resourceName(key: String): String = key.replace(wordBoundary, "_").replace('.', '_').lowercase()

/**
 * 讀出一種語言每個數量的文字
 *
 * 句子裡有兩個數量時，iOS 只把分數量的部分寫在 `substitutions`；這裡代回整句，和 Android 的寫法相同
 *
 * @receiver 一種語言的內容
 * @return 以數量為鍵的整句文字
 */
private fun JsonObject.quantityTexts(): QuantityTexts {
    val text = unitText()
    val substitution = text?.let { iosSubstitution.find(it) }
        ?: return listOfNotNull(text).associateBy { DEFAULT_QUANTITY } + pluralTexts()
    val part = getValue("substitutions").jsonObject.getValue(substitution.groupValues[1]).jsonObject
    val variable = "%${part.getValue("argNum").jsonPrimitive.content}\$lld"
    return part.pluralTexts().mapValues { (_, partText) ->
        text.replace(substitution.value, partText.replace("%arg", variable))
    }
}

/**
 * 讀出依數量分開的文字
 *
 * @receiver 一種語言或句子裡一個部分的內容
 * @return 以數量為鍵的文字；沒有分數量時是空的
 */
private fun JsonObject.pluralTexts(): QuantityTexts {
    val plural = get("variations")
        ?.jsonObject
        ?.get("plural")
        ?.jsonObject
        .orEmpty()
    return buildMap {
        plural.forEach { (quantity, variation) -> variation.jsonObject.unitText()?.let { put(quantity, it) } }
    }
}

/**
 * 讀出 String Catalog 一個項目的文字
 *
 * @receiver 一種語言或一個數量的內容
 * @return 沒有直接寫文字時為 `null`
 */
private fun JsonObject.unitText(): String? = get("stringUnit")
    ?.jsonObject
    ?.get("value")
    ?.jsonPrimitive
    ?.content

/**
 * 把字串資源的跳脫字元換成實際顯示的字元
 *
 * @receiver `strings.xml` 裡的文字
 * @return 畫面顯示的文字
 */
private fun String.unescaped(): String = resourceEscape.replace(this) { match ->
    val (code, character) = match.destructured
    when {
        code.isNotEmpty() -> code.toInt(radix = 16).toChar().toString()
        character == "n" -> "\n"
        character == "t" -> "\t"
        else -> character
    }
}

/**
 * 把變數換成只有位置的寫法，沒有寫位置時依出現的順序
 *
 * @receiver 任一個平台的文字
 * @return 例如「共 {1} 筆，{2}」
 */
private fun String.withPositionsOnly(): String {
    var count = 0
    return platformVariable.replace(this) { match ->
        count += 1
        val position = match.groupValues[1].ifEmpty { count.toString() }
        "{$position}"
    }
}
