package com.leoho.buyledger.guards

import java.io.File

/** App 設計系統的目錄，可以直接使用 Material 元件；數值與顏色仍然只能用 LeoKit */
private const val DESIGN_SYSTEM_DIRECTORY = "designsystem/"

/** 直接寫出或取自資源檔的尺寸，例如 `13.dp`、`(a + 1).sp` 與 `Dp(13f)`；LeoKit 的尺寸不需要再換算 */
private val sizeLiteral = Regex(
    """(?:[\w.]*\w|\))\s*\.\s*(?:dp|sp|em)\b|\b(?:Dp|TextUnit)\s*\([^)\n]*\)?|\bdimensionResource\b""",
)

/** 直接寫出或取自資源檔的顏色；`Color.Unspecified` 與 `Color.Transparent` 沒有顏色，可以使用 */
private val colorLiteral = Regex(
    """\bColor\s*\([^)\n]*\)?|\bColor\s*\.\s*(?!Unspecified\b|Transparent\b)\w+|\bcolorResource\b""",
)

/** 串接的點與兩旁的空白；排版會在點之前換行 */
private val spacedDot = Regex("""\s*\.\s*""")

/** 引用 Material 元件的位置，包含匯入、萬用字元與完整名稱 */
private val materialReference = Regex("""\bandroidx\.compose\.material3?\.([\w.]+|\*)""")

/**
 * 一個不是來自 LeoKit 的視覺數值或元件
 *
 * @property path 相對於掃描目錄的檔案路徑
 * @property line 行號，從 1 開始
 * @property name Material 元件的名稱，或寫在程式裡的數值
 */
internal data class VisualTokenUse(
    val path: String,
    val line: Int,
    val name: String,
) {

    /** 失敗訊息的一行，例如「customers/CustomerRow.kt:12 13.dp」 */
    override fun toString(): String = "$path:$line $name"
}

/**
 * 可以保留的例外；名稱與檔案至少要指定一個
 *
 * @property name 和 [VisualTokenUse.name] 相同的名稱；`null` 時允許整個檔案
 * @property reason 不能改用 LeoKit 的理由，不可空白
 * @property path 只適用的檔案；`null` 時適用全部畫面
 */
internal data class VisualTokenAllowance(
    val name: String? = null,
    val reason: String,
    val path: String? = null,
) {

    init {
        require(name != null || path != null) { "例外沒有指定名稱或檔案：$reason" }
        require(reason.isNotBlank()) { "${name ?: path} 的例外沒有寫理由" }
    }

    /**
     * 判斷是否涵蓋找到的位置
     *
     * @param use 找到的位置
     * @return 名稱與檔案都在適用範圍內
     */
    fun covers(use: VisualTokenUse): Boolean = (name == null || name == use.name) && (path == null || path == use.path)
}

/**
 * 找出一個目錄裡全部不是來自 LeoKit 的視覺數值與元件
 *
 * @param root 要掃描的目錄
 * @return 依檔案與行號排序的位置
 * @throws IllegalStateException 目錄裡沒有 Kotlin 原始碼，避免路徑錯誤時誤以為通過
 */
internal fun scanVisualTokens(root: File): List<VisualTokenUse> {
    val sources = root
        .walkTopDown()
        .filter { it.extension == "kt" }
        .sortedBy { it.path }
        .toList()
    check(sources.isNotEmpty()) { "${root.path} 沒有 Kotlin 原始碼" }
    return sources.flatMap { visualTokenUses(it.relativeTo(root).invariantSeparatorsPath, it.readText()) }
}

/**
 * 找出一個檔案裡不是來自 LeoKit 的視覺數值與元件
 *
 * @param path 相對於掃描目錄的檔案路徑
 * @param source 檔案內容
 * @return 依行號排序的位置
 */
internal fun visualTokenUses(path: String, source: String): List<VisualTokenUse> {
    val isDesignSystem = path.startsWith(DESIGN_SYSTEM_DIRECTORY)
    val code = codeOf(source)
    // 整份比對而不逐行：串接的呼叫會拆成多行，逐行時找不到
    val components = if (isDesignSystem) emptySequence() else materialReference.findAll(code)
    val literals = (sizeLiteral.findAll(code) + colorLiteral.findAll(code))
        // 匯入 `dp` 或 `Color` 本身不是數值
        .filterNot { code.lineAt(it.range.first).trimStart().startsWith("import ") }
    val names = components.map { it.range.first to it.groupValues[1] } +
        literals.map { it.range.first to it.value.replace(spacedDot, ".") }
    return names
        .sortedBy { (offset, _) -> offset }
        .map { (offset, name) -> VisualTokenUse(path, code.lineNumberAt(offset), name) }
        .toList()
}

/**
 * 取得某個位置所在的那一行
 *
 * @receiver 檔案內容
 * @param offset 字元的位置
 * @return 不含換行的一行
 */
private fun String.lineAt(offset: Int): String =
    substring(lastIndexOf('\n', offset - 1) + 1, indexOf('\n', offset).takeIf { it >= 0 } ?: length)

/**
 * 取得某個位置的行號
 *
 * @receiver 檔案內容
 * @param offset 字元的位置
 * @return 行號，從 1 開始
 */
private fun String.lineNumberAt(offset: Int): Int = 1 + (0 until offset).count { this[it] == '\n' }

/**
 * 去掉允許清單涵蓋的位置
 *
 * @receiver 找到的全部位置
 * @param allowances 允許清單
 * @return 要改用 LeoKit 的位置
 */
internal fun List<VisualTokenUse>.outside(allowances: List<VisualTokenAllowance>): List<VisualTokenUse> =
    filterNot { use -> allowances.any { it.covers(use) } }

/**
 * 找出允許清單裡已經用不到的例外
 *
 * @receiver 允許清單
 * @param uses 找到的全部位置
 * @return 沒有涵蓋任何位置的例外
 */
internal fun List<VisualTokenAllowance>.unusedIn(uses: List<VisualTokenUse>): List<VisualTokenAllowance> =
    filter { allowance -> uses.none(allowance::covers) }
