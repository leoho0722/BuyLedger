package com.leoho.buyledger.buildlogic

/** 從 Swift Export 產生的原始碼取出公開宣告，略過函式本體與產生器自己的程式碼 */
internal object SwiftDeclarations {

    /** 開頭之後會包住其他宣告的關鍵字 */
    private val containerKeywords = setOf("extension", "class", "enum", "struct", "protocol")

    /** 不帶存取層級、但屬於公開介面的宣告：`public enum` 的 case，以及 `public protocol` 的成員 */
    private val memberKeywords = setOf("case", "var", "func", "init", "static", "subscript", "associatedtype")

    /** 包住其他宣告的那一行：縮排、關鍵字與名稱 */
    private val containerHeader =
        Regex("""^( *)(?:\w+ )*?(${containerKeywords.joinToString("|")}) ([\w.]+).* \{$""")

    /** 在擴充裡為型別取的名稱：縮排與名稱；Kotlin 介面的巢狀型別以這種形式匯出 */
    private val nestedAlias = Regex("""^( +)public typealias (\w+) = """)

    private const val INDENT = "    "

    /** 每個產生的類別都有的接合程式碼，不是我們宣告的內容 */
    private const val GENERATED_REFERENCE = "__externalRCRef"

    /**
     * 取出 [source] 的公開宣告
     *
     * @return 每個宣告一行，巢狀的宣告以四個空格縮排
     */
    fun extract(source: String): List<String> = Scanner(source).declarations(isPublicScope = false, depth = 0)

    /**
     * 從 [declarations] 取出公開型別的完整名稱，略過產生器自己以底線開頭的型別
     *
     * @param declarations [extract] 的結果
     */
    fun typeNames(declarations: List<String>): List<String> {
        val scope = mutableListOf<String>()

        /** 進入 [indent] 這一層的 [name]，回傳包含外層的完整名稱 */
        fun enter(indent: String, name: String): String {
            while (scope.size > indent.length / INDENT.length) scope.removeLast()
            scope += name.removePrefix("ExportedKotlinPackages.")
            return scope.joinToString(".")
        }

        val names = declarations.mapNotNull { line ->
            nestedAlias.find(line)?.destructured?.let { (indent, name) ->
                return@mapNotNull enter(indent, name).takeUnless { name.startsWith("_") }
            }
            val (indent, keyword, name) = containerHeader.find(line)?.destructured ?: return@mapNotNull null
            enter(indent, name).takeUnless { keyword == "extension" || name.startsWith("_") }
        }
        return names.distinct().sorted()
    }

    /** 逐字元讀取原始碼；巢狀的宣告以遞迴處理 */
    private class Scanner(private val source: String) {

        private var position = 0

        /**
         * 讀到這一層的 `}` 或檔案結尾
         *
         * @param isPublicScope 這一層的成員不寫存取層級時是否屬於公開介面
         */
        fun declarations(isPublicScope: Boolean, depth: Int): List<String> {
            val lines = mutableListOf<String>()
            while (true) {
                val header = nextHeader() ?: return lines
                val isIncluded = isPublic(header.text, isPublicScope)
                val indent = INDENT.repeat(depth)

                if (!header.hasBody) {
                    if (isIncluded) lines += indent + header.text
                    continue
                }

                val keyword = header.text.split(' ').firstOrNull(containerKeywords::contains)
                if (keyword == null) {
                    val body = skipBody()
                    if (isIncluded) lines += indent + header.text + accessors(header.text, body)
                    continue
                }

                val members = declarations(
                    isPublicScope = isIncluded && (keyword == "protocol" || keyword == "enum"),
                    depth = depth + 1,
                )
                val isExtension = keyword == "extension"
                if (isIncluded || (isExtension && members.isNotEmpty())) {
                    lines += "$indent${header.text} {"
                    lines += members
                    lines += "$indent}"
                }
            }
        }

        /** 讀出下一個宣告的開頭；遇到這一層的 `}` 或檔案結尾時回傳 `null` */
        private fun nextHeader(): Header? {
            val text = StringBuilder()
            var parenthesisDepth = 0
            while (position < source.length) {
                if (skipComment()) continue
                val start = position
                if (skipStringLiteral()) {
                    text.append(source, start, position)
                    continue
                }
                val character = source[position++]
                when {
                    character == '(' -> parenthesisDepth++
                    character == ')' -> parenthesisDepth--
                    character == '{' && parenthesisDepth == 0 -> return Header(normalize(text), hasBody = true)
                    character == '}' && parenthesisDepth == 0 -> {
                        if (text.isBlank()) return null
                        position--
                        return Header(normalize(text), hasBody = false)
                    }
                    character == '\n' && parenthesisDepth == 0 && text.isNotBlank() ->
                        return Header(normalize(text), hasBody = false)
                }
                text.append(character)
            }
            check(parenthesisDepth == 0) { "Swift 原始碼的括號沒有成對" }
            return if (text.isBlank()) null else Header(normalize(text), hasBody = false)
        }

        /** 略過目前這個 `{` 對應的本體，回傳略過的內容 */
        private fun skipBody(): String {
            val start = position
            var depth = 1
            while (position < source.length) {
                if (skipComment() || skipStringLiteral()) continue
                when (source[position++]) {
                    '{' -> depth++
                    '}' -> if (--depth == 0) return source.substring(start, position - 1)
                }
            }
            error("Swift 原始碼的大括號沒有成對")
        }

        private fun skipComment(): Boolean {
            val end = when {
                source.startsWith("//", position) -> source.indexOf('\n', position)
                source.startsWith("/*", position) -> source.indexOf("*/", position).let { if (it < 0) it else it + 2 }
                else -> return false
            }
            position = if (end < 0) source.length else end
            return true
        }

        private fun skipStringLiteral(): Boolean {
            if (source[position] != '"') return false
            position++
            while (position < source.length && source[position] != '"') {
                position += if (source[position] == '\\') 2 else 1
            }
            check(position < source.length) { "Swift 原始碼的字串沒有結尾" }
            position++
            return true
        }

        private fun isPublic(header: String, isPublicScope: Boolean): Boolean {
            if (GENERATED_REFERENCE in header) return false
            val words = header.substringBefore('(').split(' ')
            return "public" in words || "open" in words || (isPublicScope && words.first() in memberKeywords)
        }

        /** 屬性與 subscript 標出可讀或可讀寫，其他宣告不標 */
        private fun accessors(header: String, body: String): String {
            val words = header.substringBefore('(').substringBefore(':').split(' ')
            if ("var" !in words && "subscript" !in words) return ""
            val isWritable = Regex("""^\s*set\b""", RegexOption.MULTILINE).containsMatchIn(body)
            return if (isWritable) " { get set }" else " { get }"
        }

        private fun normalize(text: CharSequence): String =
            text.trim().replace(Regex("\\s+"), " ").replace("( ", "(").replace(" )", ")")
    }

    /**
     * 宣告的開頭
     *
     * @property text 合併成一行的宣告，不含本體
     * @property hasBody 後面是否接著 `{`
     */
    private class Header(val text: String, val hasBody: Boolean)
}
