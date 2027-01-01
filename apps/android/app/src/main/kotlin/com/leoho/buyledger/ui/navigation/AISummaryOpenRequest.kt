package com.leoho.buyledger.ui.navigation

/**
 * 開啟 AI 摘要需要的內容，只放在記憶體
 *
 * @property prompt 要送給 AI 的訂單內容
 * @property providerId 提供 AI 的服務代碼
 * @property chosenModel 使用者選擇的模型；`null` 代表跟隨預設
 */
class AISummaryOpenRequest(
    val prompt: String,
    val providerId: String,
    val chosenModel: String?,
) {

    /**
     * 供系統 log 與錯誤訊息使用，不包含訂單內容
     *
     * @return 內容的長度、服務代碼與選擇的模型
     */
    override fun toString(): String =
        "AISummaryOpenRequest(prompt=${prompt.length} 字, providerId=$providerId, chosenModel=$chosenModel)"
}
