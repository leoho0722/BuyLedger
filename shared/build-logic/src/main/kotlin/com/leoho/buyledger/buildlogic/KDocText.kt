package com.leoho.buyledger.buildlogic

/**
 * 一段 KDoc 的內容，不含註解的符號
 *
 * @property summary 第一個標籤之前的文字
 * @property tags 依出現順序排列的標籤
 */
internal data class KDocText(val summary: String, val tags: List<Tag>) {

    /**
     * 一個標籤
     *
     * @property label 標籤與它說明的對象，例如 `@param name`；`@return` 沒有對象
     * @property description 對象之後的文字，包含接續的行
     */
    data class Tag(val label: String, val description: String)

    /** 解析的規則 */
    companion object {

        /** 後面接著一個對象的標籤 */
        private val tagsWithSubject = setOf("param", "property", "throws", "exception")

        /** 一行開頭的標籤 */
        private val tagPattern = Regex("""@(\w+)\s*(.*)""")

        /** 標籤說明的對象，可以用中括號或反引號括住 */
        private val subjectPattern = Regex("""\[?(`[^`]*`|[\w.]*)]?\s*(.*)""")

        /**
         * 解析原始碼中的 KDoc
         *
         * @param source KDoc 原文，包含開頭與結尾的符號
         * @return 摘要與標籤；接續的行以空白相連
         */
        fun parse(source: String): KDocText {
            val summary = mutableListOf<String>()
            val tags = mutableListOf<Tag>()
            for (line in lines(source)) {
                val match = tagPattern.matchEntire(line)
                if (match != null) {
                    tags += tag(name = match.groupValues[1], content = match.groupValues[2])
                } else if (tags.isEmpty()) {
                    summary += line
                } else {
                    tags += tags.removeLast().let { it.copy(description = "${it.description} $line".trim()) }
                }
            }
            return KDocText(summary.joinToString(" ").trim(), tags)
        }

        /**
         * 去掉註解的符號與縮排
         *
         * @param source KDoc 原文
         * @return 每一行的文字
         */
        private fun lines(source: String): List<String> = source
            .removePrefix("/**")
            .removeSuffix("*/")
            .lines()
            .mapIndexed { index, line -> if (index == 0) line.trim() else line.trim().removePrefix("*").trim() }

        /**
         * 分開標籤說明的對象與文字
         *
         * @param name 標籤的名稱，不含 `@`
         * @param content 同一行中標籤之後的文字
         * @return 一個標籤
         */
        private fun tag(name: String, content: String): Tag {
            if (name !in tagsWithSubject) return Tag("@$name", content)
            val (subject, description) = checkNotNull(subjectPattern.matchEntire(content)).destructured
            return Tag("@$name $subject", description)
        }
    }
}
