package com.leoho.buyledger.buildlogic

import com.leoho.buyledger.buildlogic.KotlinToken.Kind

/**
 * Kotlin 原始碼的一個宣告
 *
 * @property name 包含外層型別的名稱，例如 `OrderRepository.save`
 * @property line 宣告的關鍵字所在的行
 * @property keyword 宣告的關鍵字，例如 `class` 或 `fun`；列舉項目是它的名稱
 * @property modifiers 寫在關鍵字前面的修飾詞
 * @property documentation 宣告上方的 KDoc 原文；沒有寫時是 `null`
 * @property parameters 函式或主要建構式的參數
 * @property typeParameters 型別參數的名稱
 * @property returnType 函式寫明的回傳型別；沒有寫或不是函式時是 `null`
 * @property isReturnTypeInferred 函式以運算式當本體又沒有寫回傳型別時是 `true`
 */
internal data class KotlinDeclaration(
    val name: String,
    val line: Int,
    val keyword: String,
    val modifiers: Set<String>,
    val documentation: String?,
    val parameters: List<Parameter> = emptyList(),
    val typeParameters: List<String> = emptyList(),
    val returnType: String? = null,
    val isReturnTypeInferred: Boolean = false,
) {

    /**
     * 函式或主要建構式的一個參數
     *
     * @property name 參數名稱
     * @property isProperty 以 `val` 或 `var` 宣告成屬性時是 `true`
     * @property hasDocumentation 參數自己有 KDoc 時是 `true`
     */
    data class Parameter(
        val name: String,
        val isProperty: Boolean,
        val hasDocumentation: Boolean,
    )
}

/**
 * 從 Kotlin 原始碼取出每個宣告與它的 KDoc，包含私有的宣告
 *
 * 不含函式本體、lambda 與匿名物件裡的宣告。宣告的結尾由縮排判斷：分號或下一個不比它更內縮的行就是結尾。
 * 依這個規則會漏掉宣告的寫法不會略過，而是丟出例外
 */
internal object KotlinDeclarations {

    /** 可以寫在宣告或參數前面的修飾詞；後面接著另一個詞時才是修飾詞，否則是名稱 */
    private val modifiers = setOf(
        "public", "private", "internal", "protected", "expect", "actual", "open", "abstract", "final", "sealed",
        "data", "enum", "annotation", "value", "inner", "companion", "override", "lateinit", "const", "tailrec",
        "operator", "infix", "inline", "external", "suspend", "noinline", "crossinline", "vararg", "reified",
    )

    /** 各種開括號與它的閉括號；角括號只在型別參數的位置才算括號 */
    private val brackets = mapOf("(" to ")", "[" to "]", "{" to "}")

    /** 一定是宣告開頭的關鍵字，例外見 [Reader.isNestedDeclaration] */
    private val declarationKeywords = setOf("class", "interface", "fun", "val", "var", "typealias")

    /** [Reader.readMembers] 看得懂的關鍵字 */
    private val supportedKeywords =
        declarationKeywords + setOf("object", "constructor", "package", "import", "init", ";")

    /**
     * 取出 [source] 的宣告
     *
     * @param source 原始碼；要能通過編譯
     * @return 依出現順序排列的宣告，巢狀的宣告接在外層之後
     * @throws IllegalStateException 遇到看不懂的宣告時
     */
    fun extract(source: String): List<KotlinDeclaration> {
        val reader = Reader(KotlinLexer(source).tokens())
        reader.readMembers(0, reader.tokens.size, owner = null)
        return reader.declarations
    }

    /**
     * 宣告在關鍵字之前的內容
     *
     * @property keywordIndex 關鍵字的位置
     * @property documentation 宣告的 KDoc 原文；沒有寫時是 `null`
     * @property modifiers 寫在關鍵字前面的修飾詞
     */
    private class Prefix(
        val keywordIndex: Int,
        val documentation: String?,
        val modifiers: Set<String>,
    )

    /**
     * 依序讀取宣告；巢狀的型別以遞迴處理
     *
     * @property tokens 整個檔案的詞
     */
    private class Reader(val tokens: List<KotlinToken>) {

        /** 目前讀到的宣告 */
        val declarations = mutableListOf<KotlinDeclaration>()

        /**
         * 讀取檔案或型別本體的宣告
         *
         * @param start 第一個詞的位置
         * @param end 最後一個詞的下一個位置
         * @param owner 外層型別的完整名稱；在檔案最外層時是 `null`
         * @throws IllegalStateException 遇到看不懂的宣告時
         */
        fun readMembers(
            start: Int,
            end: Int,
            owner: String?,
        ) {
            var index = start
            while (index < end) {
                val prefix = readPrefix(index, end)
                val keywordIndex = prefix.keywordIndex
                if (keywordIndex >= end) return
                val keyword = text(keywordIndex)
                // 先確認看得懂，找結尾時的錯誤才會指向真正的原因
                if (keyword !in supportedKeywords) {
                    error("第 ${tokens[keywordIndex].line} 行的 $keyword 不是看得懂的宣告")
                }
                val next = declarationEnd(index, keywordIndex, end)
                when (keyword) {
                    "class", "interface", "object" -> readType(prefix, next, owner)

                    "fun" -> if (text(keywordIndex + 1) == "interface") {
                        readType(Prefix(keywordIndex + 1, prefix.documentation, prefix.modifiers), next, owner)
                    } else {
                        readFunction(prefix, next, owner)
                    }

                    "constructor" -> readConstructor(prefix, owner)

                    "val", "var" -> readProperty(prefix, next, owner)

                    "typealias" -> add(
                        prefix = prefix,
                        name = qualified(owner, text(keywordIndex + 1)),
                        typeParameters = readTypeParameters(keywordIndex + 2),
                    )
                }
                index = next
            }
        }

        /**
         * 讀取型別的標頭與本體
         *
         * @param prefix 型別在關鍵字之前的內容
         * @param end 型別的結尾
         * @param owner 外層型別的完整名稱
         */
        private fun readType(
            prefix: Prefix,
            end: Int,
            owner: String?,
        ) {
            var index = prefix.keywordIndex + 1
            val hasName = index < end && tokens[index].kind == Kind.WORD
            val name = qualified(owner, if (hasName) text(index++) else "Companion")

            val typeParameters = readTypeParameters(index)
            if (typeParameters.isNotEmpty()) index = closing(index) + 1

            // 主要建構式的標註與存取層級
            while (index < end && (text(index) == "@" || text(index) == "constructor" || text(index) in modifiers)) {
                index = maxOf(skipAnnotations(index), index + 1)
            }
            val hasConstructor = index < end && text(index) == "("
            add(
                prefix = prefix,
                name = name,
                parameters = if (hasConstructor) readParameters(index) else emptyList(),
                typeParameters = typeParameters,
            )

            if (hasConstructor) index = closing(index) + 1
            while (index < end && text(index) != "{") {
                index = if (text(index) in brackets) closing(index) + 1 else index + 1
            }
            if (index >= end) return

            val bodyEnd = closing(index)
            val membersStart = if ("enum" in prefix.modifiers) readEntries(index + 1, bodyEnd, name) else index + 1
            readMembers(membersStart, bodyEnd, name)
        }

        /**
         * 讀取列舉的項目
         *
         * @param start 列舉本體的第一個詞
         * @param end 列舉本體的結尾
         * @param owner 列舉的完整名稱
         * @return 項目之後第一個成員的位置
         */
        private fun readEntries(
            start: Int,
            end: Int,
            owner: String,
        ): Int {
            var index = start
            while (index < end) {
                val prefix = readPrefix(index, end)
                index = prefix.keywordIndex
                if (index >= end) return end
                if (text(index) == ";") return index + 1

                val name = qualified(owner, text(index))
                add(prefix, name)
                index++
                if (index < end && text(index) == "(") index = closing(index) + 1
                if (index < end && text(index) == "{") {
                    readMembers(index + 1, closing(index), name)
                    index = closing(index) + 1
                }
                if (index < end && text(index) == ",") index++
            }
            return end
        }

        /**
         * 讀取函式的標頭
         *
         * @param prefix 函式在關鍵字之前的內容
         * @param end 函式的結尾
         * @param owner 外層型別的完整名稱
         */
        private fun readFunction(
            prefix: Prefix,
            end: Int,
            owner: String?,
        ) {
            var index = prefix.keywordIndex + 1
            val typeParameters = readTypeParameters(index)
            if (typeParameters.isNotEmpty()) index = closing(index) + 1

            // 參數清單前面緊接著函式名稱；擴充函式的接收者可以有角括號或小括號
            val nameStart = index
            while (index == nameStart || text(index) != "(" || tokens[index - 1].kind != Kind.WORD) {
                index = if (text(index) == "<" || text(index) == "(") closing(index) + 1 else index + 1
            }
            val parametersEnd = closing(index)
            val returnType = readReturnType(parametersEnd + 1, end)
            add(
                prefix = prefix,
                name = qualified(owner, text(index - 1)),
                parameters = readParameters(index),
                typeParameters = typeParameters,
                returnType = returnType,
                isReturnTypeInferred = returnType == null && hasExpressionBody(parametersEnd + 1, end),
            )
        }

        /**
         * 讀取函式寫明的回傳型別
         *
         * @param start 參數清單之後的位置
         * @param end 函式的結尾
         * @return 去掉空白的型別；沒有寫時是 `null`
         */
        private fun readReturnType(start: Int, end: Int): String? {
            if (start >= end || text(start) != ":") return null
            val type = StringBuilder(text(start + 1))
            var index = start + 2
            while (index < end && !tokens[index].isFirstInLine && text(index) !in setOf("{", "=", "where")) {
                type.append(text(index++))
            }
            return type.toString()
        }

        /**
         * 判斷函式的本體是不是運算式
         *
         * @param start 參數清單之後的位置
         * @param end 函式的結尾
         * @return 本體以 `=` 開頭時是 `true`；大括號的本體或沒有本體時是 `false`
         */
        private fun hasExpressionBody(start: Int, end: Int): Boolean =
            (start until end).firstOrNull { text(it) == "=" || text(it) == "{" }?.let { text(it) == "=" } ?: false

        /**
         * 讀取次要建構式
         *
         * @param prefix 建構式在關鍵字之前的內容
         * @param owner 外層型別的完整名稱
         */
        private fun readConstructor(prefix: Prefix, owner: String?) {
            add(prefix, qualified(owner, "constructor"), parameters = readParameters(prefix.keywordIndex + 1))
        }

        /**
         * 讀取屬性
         *
         * @param prefix 屬性在關鍵字之前的內容
         * @param end 屬性的結尾
         * @param owner 外層型別的完整名稱
         */
        private fun readProperty(
            prefix: Prefix,
            end: Int,
            owner: String?,
        ) {
            var index = prefix.keywordIndex + 1
            val typeParameters = readTypeParameters(index)
            if (typeParameters.isNotEmpty()) index = closing(index) + 1

            var name = text(index++)
            // 擴充屬性的名稱在最後一個 `.` 之後
            while (index < end && !tokens[index].isFirstInLine && text(index) !in setOf(":", "=", "by", "get")) {
                if (tokens[index].kind == Kind.WORD) name = text(index)
                index = if (text(index) == "<") closing(index) + 1 else index + 1
            }
            add(prefix, qualified(owner, name), typeParameters = typeParameters)
        }

        /**
         * 讀取一個宣告在關鍵字之前的 KDoc、標註與修飾詞
         *
         * @param start 宣告的第一個詞
         * @param end 這一層的結尾
         * @return 關鍵字的位置與前面的內容；後面沒有宣告時關鍵字的位置是 [end]
         */
        private fun readPrefix(start: Int, end: Int): Prefix {
            var index = start
            var documentation: String? = null
            val found = mutableSetOf<String>()
            while (index < end) {
                val token = tokens[index]
                when {
                    token.kind == Kind.KDOC -> documentation = token.text
                    isModifier(index, end) -> found += token.text
                    token.text != "@" -> break
                }
                index = maxOf(skipAnnotations(index), index + 1)
            }
            return Prefix(index, documentation, found)
        }

        /**
         * 讀取小括號裡的參數
         *
         * @param openIndex 開括號的位置
         * @return 依宣告順序排列的參數
         */
        private fun readParameters(openIndex: Int): List<KotlinDeclaration.Parameter> =
            items(openIndex).map { (start, end) ->
                val prefix = readPrefix(start, end)
                val isProperty = text(prefix.keywordIndex) in setOf("val", "var")
                KotlinDeclaration.Parameter(
                    name = text(if (isProperty) prefix.keywordIndex + 1 else prefix.keywordIndex),
                    isProperty = isProperty,
                    hasDocumentation = prefix.documentation != null,
                )
            }

        /**
         * 讀取角括號裡的型別參數
         *
         * @param openIndex 可能是角括號的位置
         * @return 型別參數的名稱；這個位置不是角括號時是空清單
         */
        private fun readTypeParameters(openIndex: Int): List<String> {
            if (openIndex >= tokens.size || text(openIndex) != "<") return emptyList()
            return items(openIndex).map { (start, end) ->
                (start until end).map(::text).first { it !in setOf("reified", "in", "out") }
            }
        }

        /**
         * 以最外層的逗號分開括號裡的內容，容許最後多一個逗號
         *
         * 緊接在名稱後面的 `<` 才是角括號；參數的預設值也可以比較大小，這時 `<` 前面有空白
         *
         * @param openIndex 開括號的位置
         * @return 每一項的第一個詞與結尾的位置
         */
        private fun items(openIndex: Int): List<Pair<Int, Int>> {
            val end = closing(openIndex)
            val items = mutableListOf<Pair<Int, Int>>()
            var start = openIndex + 1
            var index = start
            while (index < end) {
                if (text(index) == ",") {
                    items += start to index
                    start = index + 1
                }
                val isBracket = text(index) in brackets || (text(index) == "<" && isAdjacentToPrevious(index))
                index = if (isBracket) closing(index) + 1 else index + 1
            }
            if (start < end) items += start to end
            return items
        }

        /**
         * 找出宣告的結尾
         *
         * @param start 宣告的第一個詞，它的縮排是這個宣告的縮排
         * @param keywordIndex 關鍵字的位置
         * @param end 這一層的結尾
         * @return 分號或下一個宣告的第一個詞；都沒有時是 [end]
         * @throws IllegalStateException 結尾之前有另一個宣告時，否則它會被當成這個宣告的內容而沒有檢查
         */
        private fun declarationEnd(
            start: Int,
            keywordIndex: Int,
            end: Int,
        ): Int {
            var index = keywordIndex + 1
            if (text(keywordIndex) == ";") return index
            while (index < end) {
                val token = tokens[index]
                if (token.text == ";" || (token.isFirstInLine && token.column <= tokens[start].column)) return index
                if (isNestedDeclaration(index, text(keywordIndex))) error("第 ${token.line} 行的宣告不是從這一層的縮排開始")
                index = if (token.kind == Kind.SYMBOL && token.text in brackets) closing(index) + 1 else index + 1
            }
            return end
        }

        /**
         * 判斷一個宣告的內容裡，這個位置是不是另一個宣告
         *
         * @param index 括號外面的位置
         * @param outerKeyword 外面那個宣告的關鍵字
         * @return 行首的 KDoc 與宣告的關鍵字是 `true`；`::class`、`fun interface`、沒有接收者的匿名函式、
         *     匿名物件與類別標頭的主要建構式不是另一個宣告
         */
        private fun isNestedDeclaration(index: Int, outerKeyword: String): Boolean {
            val token = tokens[index]
            if (token.kind == Kind.KDOC) return token.isFirstInLine
            return when (token.text) {
                "object" -> tokens[index + 1].kind == Kind.WORD || text(index - 1) == "companion"
                "constructor" -> outerKeyword != "class" && (token.isFirstInLine || text(index - 1) in modifiers)
                !in declarationKeywords -> false
                "class" -> text(index - 1) != ":"
                "interface" -> text(index - 1) != "fun"
                "fun" -> text(index + 1) != "("
                else -> true
            }
        }

        /**
         * 判斷這個位置的詞是不是緊接在前一個詞後面
         *
         * @param index 詞的位置，不能是第一個詞
         * @return 同一行而且中間沒有空白時是 `true`
         */
        private fun isAdjacentToPrevious(index: Int): Boolean {
            val previous = tokens[index - 1]
            return previous.line == tokens[index].line &&
                previous.column + previous.text.length == tokens[index].column
        }

        /**
         * 略過連續的標註與它們的引數
         *
         * @param start 可能是標註的位置
         * @return 標註之後的位置；這個位置不是標註時就是 [start]
         */
        private fun skipAnnotations(start: Int): Int {
            var index = start
            while (index < tokens.size && text(index) == "@") {
                index += 2
                while (text(index) == "." || text(index) == ":") index += 2
                if (text(index) == "<") index = closing(index) + 1
                // 引數一定緊接在名稱後面；換行之後的小括號屬於別的內容
                if (text(index) == "(" && !tokens[index].isFirstInLine) index = closing(index) + 1
            }
            return index
        }

        /**
         * 這個位置的詞是不是修飾詞
         *
         * @param index 要判斷的位置
         * @param end 這一層的結尾
         * @return 後面接著另一個詞或標註時是 `true`；`value` 等詞也可以當名稱
         */
        private fun isModifier(index: Int, end: Int): Boolean = text(index) in modifiers && index + 1 < end &&
            (tokens[index + 1].kind == Kind.WORD || text(index + 1) == "@")

        /**
         * 找出對應的閉括號
         *
         * @param openIndex 開括號的位置，可以是角括號
         * @return 閉括號的位置
         * @throws IllegalStateException 括號沒有成對時
         */
        private fun closing(openIndex: Int): Int {
            val open = text(openIndex)
            val close = brackets[open] ?: ">"
            var index = openIndex + 1
            while (index < tokens.size) {
                if (tokens[index].kind == Kind.SYMBOL) {
                    if (text(index) == close) return index
                    if (text(index) in brackets.values) break
                    if (text(index) in brackets || (open == "<" && text(index) == "<")) index = closing(index)
                }
                index++
            }
            error("第 ${tokens[openIndex].line} 行的 $open 沒有對應的 $close")
        }

        /**
         * 記錄一個宣告
         *
         * @param prefix 宣告在關鍵字之前的內容
         * @param name 完整名稱
         * @param parameters 參數
         * @param typeParameters 型別參數的名稱
         * @param returnType 函式寫明的回傳型別
         * @param isReturnTypeInferred 函式以運算式當本體又沒有寫回傳型別時是 `true`
         */
        private fun add(
            prefix: Prefix,
            name: String,
            parameters: List<KotlinDeclaration.Parameter> = emptyList(),
            typeParameters: List<String> = emptyList(),
            returnType: String? = null,
            isReturnTypeInferred: Boolean = false,
        ) {
            declarations += KotlinDeclaration(
                name = name,
                line = tokens[prefix.keywordIndex].line,
                keyword = text(prefix.keywordIndex),
                modifiers = prefix.modifiers,
                documentation = prefix.documentation,
                parameters = parameters,
                typeParameters = typeParameters,
                returnType = returnType,
                isReturnTypeInferred = isReturnTypeInferred,
            )
        }

        /**
         * 取得 [index] 的文字
         *
         * @param index 詞的位置
         * @return 這個詞的文字
         */
        private fun text(index: Int): String = tokens[index].text

        /**
         * 組出包含外層型別的名稱
         *
         * @param owner 外層型別的完整名稱；在檔案最外層時是 `null`
         * @param name 宣告自己的名稱
         * @return 以 `.` 連接的名稱
         */
        private fun qualified(owner: String?, name: String): String = if (owner == null) name else "$owner.$name"
    }
}
