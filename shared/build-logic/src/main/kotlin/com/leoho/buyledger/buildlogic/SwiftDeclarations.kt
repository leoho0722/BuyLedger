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

    /** 在擴充裡為型別取的名稱：縮排、名稱與原本的型別；Kotlin 介面的巢狀型別以這種形式匯出 */
    private val nestedAlias = Regex("""^( +)public typealias (\w+) = ([\w.]+)""")

    /** [extract] 的結果裡每一層巢狀的縮排 */
    private const val INDENT = "    "

    /** 每個產生的類別都有的接合程式碼，不是我們宣告的內容 */
    private const val GENERATED_REFERENCE = "__externalRCRef"

    /**
     * 取出 [source] 的公開宣告
     *
     * @param source 一個 Swift 原始碼檔的全文
     * @return 每個宣告一行，巢狀的宣告以四個空格縮排；包住其他宣告的另有一行 `}`
     * @throws IllegalStateException 函式與屬性等本體的大括號、宣告的圓括號或字串沒有成對時；包住其他宣告的大括號不檢查
     */
    fun extract(source: String): List<String> = Scanner(source).declarations(isPublicScope = false, depth = 0)

    /**
     * 從 [declarations] 取出公開型別的完整名稱，略過產生器自己以底線開頭的型別
     *
     * @param declarations [extract] 的結果
     * @return 不重複並排序的名稱，以 `.` 連接外層型別，不含 `ExportedKotlinPackages.` 前綴
     */
    fun typeNames(declarations: List<String>): List<String> = declaredTypes(declarations)
        .filterNot { it.simpleName.startsWith("_") }
        .map { it.name }
        .distinct()
        .sorted()

    /**
     * 從 [declarations] 取出公開列舉的完整名稱，包含 Kotlin 介面裡的列舉以別名匯出的名稱
     *
     * @param declarations [extract] 的結果
     * @return 以 `.` 連接外層型別的名稱，不含 `ExportedKotlinPackages.` 前綴
     */
    fun enumNames(declarations: List<String>): Set<String> {
        val types = declaredTypes(declarations)
        val enums = types.filter { it.keyword == "enum" }.map { it.name }.toSet()
        return enums + types.filter { it.aliasTarget in enums }.map { it.name }
    }

    /**
     * 從 [declarations] 取出公開型別與別名
     *
     * @param declarations [extract] 的結果
     * @return 依宣告順序的型別，不含擴充
     */
    private fun declaredTypes(declarations: List<String>): List<DeclaredType> {
        val scope = mutableListOf<String>()

        /** 進入 [indent] 這一層的 [name]，回傳包含外層的完整名稱 */
        fun enter(indent: String, name: String): String {
            while (scope.size > indent.length / INDENT.length) scope.removeLast()
            scope += name.removePrefix("ExportedKotlinPackages.")
            return scope.joinToString(".")
        }

        return declarations.mapNotNull { line ->
            nestedAlias.find(line)?.destructured?.let { (indent, name, target) ->
                return@mapNotNull DeclaredType(enter(indent, name), name, "typealias", target.substringAfterLast('.'))
            }
            val (indent, keyword, name) = containerHeader.find(line)?.destructured ?: return@mapNotNull null
            val fullName = enter(indent, name)
            if (keyword == "extension") null else DeclaredType(fullName, name, keyword)
        }
    }

    /**
     * 逐字元讀取原始碼；巢狀的宣告以遞迴處理
     *
     * @property source 一個 Swift 原始碼檔的全文
     */
    private class Scanner(private val source: String) {

        /** 下一個要讀的字元在 [source] 的位置 */
        private var position = 0

        /**
         * 讀到這一層的 `}` 或檔案結尾
         *
         * 包住其他宣告的以遞迴讀取，其他宣告的本體略過；擴充本身不必公開，有公開的成員就列出
         *
         * @param isPublicScope 這一層的成員不寫存取層級時是否屬於公開介面
         * @param depth 巢狀層數，決定縮排；最外層是 0
         * @return 這一層的公開宣告，依原始碼順序
         * @throws IllegalStateException 函式與屬性等本體的大括號、宣告的圓括號或字串沒有成對時；包住其他宣告的大括號不檢查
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

        /**
         * 讀出下一個宣告的開頭
         *
         * 開頭在圓括號外的 `{`、`}` 或換行處結束；註解略過，跨行的參數清單合併成一行
         *
         * @return 下一個宣告的開頭；遇到這一層的 `}` 或檔案結尾時是 `null`
         * @throws IllegalStateException 字串沒有結尾，或讀到檔案結尾時圓括號沒有成對
         */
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

        /**
         * 略過目前這個 `{` 對應的本體
         *
         * 呼叫時 [position] 要在 `{` 之後；註解與字串裡的大括號不算
         *
         * @return 略過的內容，不含結尾的 `}`
         * @throws IllegalStateException 本體的大括號或字串沒有成對時
         */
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

        /**
         * 目前位置是註解開頭時略過整個註解
         *
         * 行註解停在換行字元之前，換行仍能結束宣告；沒有結尾的區塊註解略過到檔案結尾
         *
         * @return 有略過時是 `true`
         */
        private fun skipComment(): Boolean {
            val end = when {
                source.startsWith("//", position) -> source.indexOf('\n', position)
                source.startsWith("/*", position) -> source.indexOf("*/", position).let { if (it < 0) it else it + 2 }
                else -> return false
            }
            position = if (end < 0) source.length else end
            return true
        }

        /**
         * 目前位置是 `"` 時略過整個字串常數，跳脫的字元不會結束字串
         *
         * @return 有略過時是 `true`
         * @throws IllegalStateException 字串沒有結尾時
         */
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

        /**
         * 判斷宣告是否屬於公開介面
         *
         * 產生器的接合程式碼一律不算
         *
         * @param header 合併成一行的宣告
         * @param isPublicScope 這一層的成員不寫存取層級時是否屬於公開介面
         * @return 寫了 `public` 或 `open`，或在公開的範圍內以成員關鍵字開頭時是 `true`
         */
        private fun isPublic(header: String, isPublicScope: Boolean): Boolean {
            if (GENERATED_REFERENCE in header) return false
            val words = header.substringBefore('(').split(' ')
            return "public" in words || "open" in words || (isPublicScope && words.first() in memberKeywords)
        }

        /**
         * 屬性與 subscript 標出可讀或可讀寫，其他宣告不標
         *
         * @param header 合併成一行的宣告
         * @param body 宣告的本體；有以 `set` 開頭的行代表可寫
         * @return 接在宣告後面的 `{ get }` 或 `{ get set }` (前面帶一個空格)；其他宣告是空字串
         */
        private fun accessors(header: String, body: String): String {
            val words = header.substringBefore('(').substringBefore(':').split(' ')
            if ("var" !in words && "subscript" !in words) return ""
            val isWritable = Regex("""^\s*set\b""", RegexOption.MULTILINE).containsMatchIn(body)
            return if (isWritable) " { get set }" else " { get }"
        }

        /**
         * 把宣告整理成一行
         *
         * @param text 讀到的宣告
         * @return 去掉前後空白、把連續空白合併成一個空格，並移除圓括號內側的空格
         */
        private fun normalize(text: CharSequence): String = text
            .trim()
            .replace(Regex("\\s+"), " ")
            .replace("( ", "(")
            .replace(" )", ")")
    }

    /**
     * 一個公開型別或別名
     *
     * @property name 以 `.` 連接外層型別的名稱，不含 `ExportedKotlinPackages.` 前綴
     * @property simpleName 不含外層型別的名稱
     * @property keyword 宣告的關鍵字，例如 `class`、`enum` 與 `typealias`
     * @property aliasTarget 別名指向的型別，不含模組名稱；不是別名時為 `null`
     */
    private class DeclaredType(
        val name: String,
        val simpleName: String,
        val keyword: String,
        val aliasTarget: String? = null,
    )

    /**
     * 宣告的開頭
     *
     * @property text 合併成一行的宣告，不含本體
     * @property hasBody 後面是否接著 `{`
     */
    private class Header(val text: String, val hasBody: Boolean)
}
