package com.leoho.buyledger.shared.data

/**
 * 帳本不能使用的原因與要顯示的內容，平台放在啟動準備的 `explanation` 裡
 *
 * @property reason 不能使用的原因
 * @property hasUnfinishedMove 使用者已經確認移開，但帳本還在原本的位置，下次啟動會接著移開
 */
public data class LaunchFailure(val reason: LaunchFailureReason, val hasUnfinishedMove: Boolean) {

    /**
     * 轉成 `explanation`
     *
     * @return 內容相同時字串也相同
     */
    public fun encode(): String = listOf(reason.name, hasUnfinishedMove).joinToString(SEPARATOR)

    /** 字串的格式與解讀 */
    public companion object {

        /** 每一項之間的分隔 */
        private const val SEPARATOR = "@"

        /** [encode] 寫入的項目數量 */
        private const val PART_COUNT = 2

        /**
         * 解讀 [encode] 產生的字串
         *
         * @param explanation [encode] 的結果
         * @return 原本的內容；字串不是由 [encode] 產生時為 `null`
         */
        public fun decode(explanation: String): LaunchFailure? {
            val parts = explanation.split(SEPARATOR)
            if (parts.size != PART_COUNT) return null
            val reason = LaunchFailureReason.find(parts[0]) ?: return null
            val hasUnfinishedMove = parts[1].toBooleanStrictOrNull() ?: return null
            return LaunchFailure(reason, hasUnfinishedMove)
        }
    }
}

/**
 * 帳本不能使用的原因；名稱會寫進移開的紀錄，不可以改名
 *
 * @param resolutions 可以選的處置，依畫面順序；不會改變帳本的在前，至少有一個
 */
public enum class LaunchFailureReason(vararg resolutions: LaunchResolution) {

    /** 這次打不開，或沒有檢查完；檔案沒有被判定毀損，一直打不開時仍可以移開 */
    UNREADABLE(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),

    /** 檔案由較新版本的 App 寫入；同一個版本再試也打不開 */
    NEWER_SCHEMA(LaunchResolution.MOVE_ASIDE),

    /** 檔案毀損：內容不是資料庫、完整性檢查沒有通過，或原本的內容不見了；再試一次不會改變檔案 */
    DAMAGED(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),

    /**
     * 連續 [MAX_INTERRUPTIONS] 次在開啟帳本的途中結束，所以這次不自動開啟；帳本可能是好的，再試一次會再開啟一次
     */
    OPENING_INTERRUPTED(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),

    /** 檔案沒有毀損，但沒有更新成這個版本的格式；內容沒有改變，不提供移開，以免移走完好的帳本 */
    NOT_UPGRADED(LaunchResolution.RETRY),

    /** 以前使用過的帳本不見了；沒有帳本可以移開，要使用者同意才建立空的帳本，以免當成第一次使用 */
    MISSING(LaunchResolution.START_EMPTY),

    /** 沒有帳本，也建立不出新的，例如空間不足；沒有帳本可以移開 */
    NOT_CREATED(LaunchResolution.RETRY),

    /**
     * 帳本可以開啟但沒有訂單，而要保留其他檔案的紀錄寫不進去；先不讓使用者新增訂單，以免之後刪掉唯一的資料
     *
     * 只有 iOS 會回報，Android 沒有舊版留下的檔案
     */
    RECORD_NOT_WRITTEN(LaunchResolution.RETRY),

    ;

    /** 可以選的處置，依畫面順序；不會改變帳本的在前，至少有一個 */
    public val choices: List<LaunchResolutionChoice> = resolutions.map(::LaunchResolutionChoice)

    /** 由保存的名稱找回原因，以及自動開啟帳本的上限 */
    public companion object {

        /** 連續幾次在開啟帳本的途中結束之後，不再自動開啟；次數由平台記錄，回報可不可以使用之後歸零 */
        public const val MAX_INTERRUPTIONS: Int = 3

        /**
         * 以名稱尋找原因
         *
         * @param name 保存的 [LaunchFailureReason.name]
         * @return 名稱相同的原因；不認得時為 `null`
         */
        public fun find(name: String): LaunchFailureReason? = entries.find { it.name == name }
    }
}

/**
 * 帳本不能使用時可以選的處置
 *
 * @property code 交給共用啟動階段的代碼
 * @property startsEmptyLedger 之後是否從空白帳本開始；是的時候要先確認，App 鎖定時也要先解鎖
 */
public enum class LaunchResolution(public val code: String, public val startsEmptyLedger: Boolean) {

    /** 再試一次啟動準備，不會改變帳本 */
    RETRY("retry", startsEmptyLedger = false),

    /** 把整個帳本移到保留區，從空白帳本開始 */
    MOVE_ASIDE("moveAside", startsEmptyLedger = true),

    /** 沒有帳本可以移開，直接建立空白帳本 */
    START_EMPTY("startEmpty", startsEmptyLedger = true),

    ;

    /** 由代碼找回處置 */
    public companion object {

        /**
         * 以代碼尋找處置
         *
         * @param code [LaunchResolution.code]
         * @return 代碼相同的處置；不認得時為 `null`
         */
        public fun find(code: String): LaunchResolution? = entries.find { it.code == code }
    }
}

/**
 * 清單裡的一個處置；列舉直接放進清單時 Swift 讀不到
 *
 * @property resolution 可以選的處置
 */
public data class LaunchResolutionChoice(val resolution: LaunchResolution)
