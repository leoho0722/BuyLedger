package com.leoho.buyledger.launch

/**
 * 帳本不能使用的原因與要顯示的內容，放在共用啟動階段的 `explanation` 裡，只有 Android 解讀
 *
 * @property reason 不能使用的原因
 * @property hasUnfinishedMove 使用者已經確認移開，但帳本還在原本的位置，下次啟動會接著移開
 */
data class LedgerFailure(
    val reason: Reason,
    val hasUnfinishedMove: Boolean = false,
) {

    /** 不能使用的原因；移開還沒做完時名稱也會寫進 [LedgerMoveRecord] */
    enum class Reason {

        /** 這次打不開，或沒有檢查完；檔案沒有被判定毀損，再試一次可能會成功 */
        UNREADABLE,

        /** 檔案由較新版本的 App 寫入 */
        NEWER_SCHEMA,

        /** 檔案確定毀損：內容不是資料庫、完整性檢查沒有通過，或原本的內容不見了 */
        DAMAGED,

        /** 沒有帳本，也建立不出新的，例如空間不足 */
        NOT_CREATED,
    }

    /**
     * 轉成 `explanation`
     *
     * @return 內容相同時字串也相同
     */
    fun encode(): String = listOf(reason.name, hasUnfinishedMove).joinToString(SEPARATOR)

    /** 字串的格式與解讀 */
    companion object {

        /** 每一項之間的分隔 */
        private const val SEPARATOR = "@"

        /** [encode] 寫入的項目數量 */
        private const val PART_COUNT = 2

        /**
         * 解讀 [encode] 產生的字串
         *
         * @param explanation [encode] 的結果
         * @return 原本的內容
         * @throws IllegalArgumentException 字串不是由 [encode] 產生時
         */
        fun decode(explanation: String): LedgerFailure {
            val parts = explanation.split(SEPARATOR)
            require(parts.size == PART_COUNT) { "不是 LedgerFailure 產生的字串" }
            val (reason, hasUnfinishedMove) = parts
            return LedgerFailure(
                reason = Reason.valueOf(reason),
                hasUnfinishedMove = hasUnfinishedMove.toBooleanStrict(),
            )
        }
    }
}

/**
 * 帳本不能使用時可以選的處置
 *
 * @property code 交給共用啟動階段的代碼
 */
enum class LedgerResolution(val code: String) {

    /** 把整個帳本移到保留區，以空白帳本開始 */
    MOVE_ASIDE("moveAside"),

    /** 再試一次啟動準備 */
    RETRY("retry"),
}
