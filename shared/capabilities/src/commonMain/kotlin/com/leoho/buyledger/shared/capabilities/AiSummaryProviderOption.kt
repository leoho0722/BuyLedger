package com.leoho.buyledger.shared.capabilities

/**
 * 可以選用的 AI 摘要供應商
 *
 * @property id 供應商代碼，也是偏好設定保存的字串
 * @property defaultModel 內建的預設模型，從未收到後端的選單時使用
 */
public data class AiSummaryProviderOption(val id: String, val defaultModel: String) {

    /** 使用者自填的金鑰在安全儲存裡的帳號名稱；發佈後不可改，否則找不到已經存過的金鑰 */
    public val credentialAccount: String
        get() = id

    /** 供應商目錄 */
    public companion object {

        /** Anthropic 的 Claude 系列模型 */
        public val ANTHROPIC: AiSummaryProviderOption = AiSummaryProviderOption(
            id = "anthropic",
            defaultModel = "claude-sonnet-5-6",
        )

        /** 全部供應商，依選單顯示的順序 */
        public val all: List<AiSummaryProviderOption> = listOf(ANTHROPIC)

        /** 沒有設定或代碼認不得時使用的供應商 */
        public val defaultOption: AiSummaryProviderOption = ANTHROPIC

        /**
         * 依代碼找出供應商
         *
         * @param id 供應商代碼
         * @return 目錄中的供應商；沒有這個代碼時為 `null`
         */
        public fun find(id: String): AiSummaryProviderOption? = all.firstOrNull { it.id == id }
    }
}
