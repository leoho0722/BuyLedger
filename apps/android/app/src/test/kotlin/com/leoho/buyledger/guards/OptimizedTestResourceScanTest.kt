package com.leoho.buyledger.guards

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 掃描 `:optimized-test` 使用的字串資源；它從 App 外面以名稱讀取字串，資源改名時仍能編譯 */
class OptimizedTestResourceScanTest {

    /** 驗證原始碼裡的每個資源名稱都有對應的字串，失敗時列出檔案與名稱 */
    @Test
    fun resourceNames_全部原始碼_字串資源都存在() {
        // Given
        // 單元測試的工作目錄是模組的目錄
        val sources = File("../optimized-test/src")
            .walkTopDown()
            .filter { it.extension == "kt" }
            .associate { it.name to it.readText() }
        // 複數資源的名稱後面有數量，以字串讀取時找不到，所以不算存在
        val resources = readLocalizedTexts(traditionalChineseResources.inputStream()).map { it.name }.toSet()

        // When
        val missing = sources.flatMap { (file, source) -> (resourceNames(source) - resources).map { "$file $it" } }

        // Then
        assertTrue(sources.values.any { resourceNames(it).isNotEmpty() }, "沒有掃到任何資源名稱")
        assertEquals("", missing.joinToString("\n"), "values/strings.xml 沒有這些字串")
    }

    /** 驗證直接傳入與經過包裝函式的名稱都找得到，其他文字與資源類型不算 */
    @Test
    fun resourceNames_各種字串_只有資源名稱() {
        // Given
        val source = """
            app.tap("loading")
            app.type("orders_list_label_customer_name", "王小明")
            addOption(rowName = "orders_detail_label_order_source", option = "社團")
            resources.getIdentifier(name, "string", PACKAGE_NAME)
            device.executeShellCommand("am force-stop com.leoho.buyledger")
        """

        // When
        val names = resourceNames(source)

        // Then
        assertEquals(
            setOf("loading", "orders_list_label_customer_name", "orders_detail_label_order_source"),
            names,
        )
    }

    /**
     * 找出原始碼裡的資源名稱
     *
     * 不看傳給哪個函式，之後新增的包裝函式才不會漏掉；測試要輸入的文字不要只用小寫英文，會被當成名稱
     *
     * @param source 檔案內容
     * @return 只由小寫英文、數字與底線組成的字串
     */
    private fun resourceNames(source: String): Set<String> =
        nameLiteral.findAll(source).map { it.groupValues[1] }.toSet() - RESOURCE_TYPE

    /** 判斷資源名稱的寫法 */
    private companion object {

        /** 可能是資源名稱的字串 */
        val nameLiteral = Regex("\"([a-z][a-z0-9_]*)\"")

        /** `getIdentifier` 的資源類型，寫法和名稱相同 */
        const val RESOURCE_TYPE = "string"
    }
}
