package com.leoho.buyledger.testing

/**
 * 停用與還原裝置的輸入法
 *
 * 只能由主控測試的執行緒使用
 */
internal class DeviceInputMethods {

    /** 停用之前的設定，每一項是名稱與值；沒有停用時是空的 */
    private var originalSettings = emptyList<Pair<String, String>>()

    /** 停用每一個輸入法；已經停用時不做任何事 */
    fun disableAll() {
        if (originalSettings.isNotEmpty()) return
        originalSettings = settingNames.map { it to runShellCommand("settings get secure $it").trim() }
        val current = runShellCommand("settings get secure $DEFAULT_INPUT_METHOD").trim()
        // 使用中的最後才停用，系統才不會換成另一個
        enabledInputMethods().sortedBy { it == current }.forEach { runShellCommand("ime disable $it") }
    }

    /** 還原 [disableAll] 停用的輸入法，包括啟用的語言與正在使用的一種 */
    fun restore() {
        originalSettings.forEach { (name, value) ->
            val command = if (value == NO_SETTING) "delete secure $name" else "put secure $name $value"
            runShellCommand("settings $command")
        }
        originalSettings = emptyList()
    }

    /** 輸入法的設定名稱，以及不需要實例就能做的復原 */
    companion object {

        /** 目前使用的輸入法 */
        private const val DEFAULT_INPUT_METHOD = "default_input_method"

        /** 讀取沒有設定過的項目時得到的內容 */
        private const val NO_SETTING = "null"

        /** 依還原的順序：先啟用輸入法與語言，才能指定使用哪一個 */
        private val settingNames =
            listOf("enabled_input_methods", DEFAULT_INPUT_METHOD, "selected_input_method_subtype")

        /**
         * 啟用裝置預設的輸入法，沒有任何一個啟用時才執行
         *
         * 測試停用輸入法之後行程中斷，就沒有機會還原；之後需要螢幕鍵盤的測試會因此失去作用
         */
        fun recoverFromInterruptedTest() {
            if (enabledInputMethods().isEmpty()) runShellCommand("ime reset")
        }

        /**
         * 目前啟用的輸入法
         *
         * @return 輸入法的識別碼
         */
        private fun enabledInputMethods(): List<String> =
            runShellCommand("ime list -s").lines().map { it.trim() }.filter { it.isNotEmpty() }
    }
}
