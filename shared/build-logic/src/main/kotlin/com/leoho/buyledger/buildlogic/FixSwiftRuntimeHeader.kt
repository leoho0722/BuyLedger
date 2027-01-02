package com.leoho.buyledger.buildlogic

import org.gradle.api.Action
import org.gradle.api.Task

/**
 * 修正 Kotlin 2.5.0 的 Swift Export 執行期標頭檔 (KT-90382)，接在產生 Swift package 的任務之後
 *
 * 建立包裝的兩個方法會把保留的參照交給呼叫端，標頭檔卻沒有標註，所以每個交給 Swift 的 Kotlin 物件都不會釋放
 */
class FixSwiftRuntimeHeader : Action<Task> {

    /**
     * 改寫任務輸出裡的每個 `KotlinBase.h`
     *
     * @param task 產生 Swift package 的任務
     * @throws IllegalStateException 輸出沒有 `KotlinBase.h`，或 [annotateOwnership] 失敗時
     */
    override fun execute(task: Task) {
        val headers = task.outputs.files.asFileTree
            .filter { it.name == "KotlinBase.h" }
            .files
        check(headers.isNotEmpty()) { "${task.path} 的輸出沒有 KotlinBase.h" }
        headers.forEach { it.writeText(annotateOwnership(it.readText())) }
    }

    /** 標頭檔內容的改寫規則 */
    companion object {

        /** 這裡補上的標註；帶有編號，用來和 Kotlin 自己加上的區分 */
        private const val PATCHED_OWNERSHIP = "NS_RETURNS_RETAINED /* KT-90382 */ "

        /** Kotlin 可能使用的標註寫法 */
        private val ownership = Regex("ns_returns_retained", RegexOption.IGNORE_CASE)

        /** 用來找出建立包裝的兩個方法的文字，標註插在它們前面 */
        private val factories =
            listOf("NS_SWIFT_NAME(__createClassWrapper(", "NS_SWIFT_NAME(__createProtocolWrapper(")

        /**
         * 補上缺少的標註
         *
         * 已經補過的方法維持原樣
         *
         * @param header `KotlinBase.h` 的內容
         * @return 兩個建立包裝的方法都有標註的內容
         * @throws IllegalStateException 找不到要標註的方法，或 Kotlin 已經自己標註時
         */
        internal fun annotateOwnership(header: String): String = factories.fold(header) { text, factory ->
            val position = text.indexOf(factory)
            check(position >= 0) { "KotlinBase.h 沒有 $factory，確認目前的 Kotlin 版本是否還需要修正 KT-90382" }

            val preceding = text.substring(0, position)
            val following = text.substring(position)
            if (preceding.endsWith(PATCHED_OWNERSHIP)) return@fold text

            val declaration = preceding.substringAfterLast(';') + following.substringBefore(';')
            check(ownership !in declaration) {
                "Kotlin 已經修正 KT-90382，刪除 FixSwiftRuntimeHeader 與使用它的地方 (見 shared/README.md)"
            }
            preceding + PATCHED_OWNERSHIP + following
        }
    }
}
