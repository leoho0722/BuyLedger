package com.leoho.buyledger.shared.presentation.ordermerge

/**
 * 合併訂單畫面的狀態
 *
 * @property content 候選清單的內容
 * @property searchText 搜尋框的文字，原樣保存
 * @property step 目前的步驟
 * @property loadingCandidateId 正在讀取的候選訂單編號；沒有時為 `null`
 * @property notice 要顯示的說明；沒有時為 `null`
 * @property isFinished 合併已經完成或取消，之後的操作沒有作用
 * @property board 全部候選列，只給 reducer 使用
 * @property pendingSecondaryId 挑選照片途中的副訂單編號，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class OrderMergeState internal constructor(
    val content: OrderMergeContent,
    val searchText: String,
    val step: OrderMergeStep,
    val loadingCandidateId: String?,
    val notice: OrderMergeNotice?,
    val isFinished: Boolean,
    internal val board: OrderMergeBoard?,
    internal val pendingSecondaryId: String?,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 候選清單的內容
     * @param searchText 搜尋框的文字
     * @param step 目前的步驟
     * @param loadingCandidateId 正在讀取的候選訂單編號
     * @param notice 要顯示的說明
     * @param isFinished 合併是否已經完成或取消
     */
    public constructor(
        content: OrderMergeContent,
        searchText: String,
        step: OrderMergeStep,
        loadingCandidateId: String?,
        notice: OrderMergeNotice?,
        isFinished: Boolean,
    ) : this(
        content,
        searchText,
        step,
        loadingCandidateId,
        notice,
        isFinished,
        board = null,
        pendingSecondaryId = null,
    )
}

/** 候選清單顯示的內容 */
public sealed interface OrderMergeContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : OrderMergeContent

    /** 還沒有讀到任何內容就失敗了 */
    public data object Failed : OrderMergeContent

    /**
     * 已經讀到訂單
     *
     * @property sections 依日期由新到舊排列的區段；沒有可合併或符合搜尋的訂單時是空清單
     */
    public data class Loaded(val sections: List<OrderMergeSection>) : OrderMergeContent
}

/**
 * 一天的候選訂單
 *
 * @property dayKind 這一天和建立區段當下的關係，區段標題的文字由平台產生
 * @property dayStartEpochMillis 這一天開始的時間 (Unix 毫秒)，也是區段的識別值
 * @property candidates 當天的候選訂單，依訂單清單的順序排列
 * @property filterNotice 候選清單只列出哪些訂單的說明；只有最後一個區段有
 */
public data class OrderMergeSection(
    val dayKind: OrderMergeDayKind,
    val dayStartEpochMillis: Long,
    val candidates: List<OrderMergeCandidate>,
    val filterNotice: OrderMergeFilterNotice?,
)

/** 區段日期和今天的關係 */
public enum class OrderMergeDayKind {

    /** 今天 */
    TODAY,

    /** 昨天 */
    YESTERDAY,

    /** 今年的其他日子 */
    SAME_YEAR,

    /** 其他年份的日子 */
    OTHER_YEAR,
}

/**
 * 候選清單的篩選條件
 *
 * @property currencyCode 候選訂單的幣別代碼
 * @property customerName 候選訂單的客戶名稱
 */
public data class OrderMergeFilterNotice(val currencyCode: String, val customerName: String)

/**
 * 候選清單的一列
 *
 * @property id 訂單編號
 * @property customerName 客戶名稱
 * @property itemSummary 商品摘要，一項一行；沒有商品時為 `null`
 * @property categories 去除前後空白且非空的商品類別
 * @property chargedAmount 向客戶收取金額的正規化十進位字串，單位是新台幣
 * @property dateEpochMillis 訂單日期 (Unix 毫秒)
 */
public data class OrderMergeCandidate(
    val id: String,
    val customerName: String,
    val itemSummary: String?,
    val categories: List<String>,
    val chargedAmount: String,
    val dateEpochMillis: Long,
)

/** 合併流程的步驟 */
public sealed interface OrderMergeStep {

    /** 選擇要合併的第二筆訂單 */
    public data object SelectCandidate : OrderMergeStep

    /**
     * 兩筆訂單的照片超過上限，挑選要保留的照片
     *
     * @property photos 主訂單的照片在前、副訂單的照片在後
     * @property maximumCount 最多可以保留的張數
     */
    public data class SelectPhotos(val photos: List<OrderMergePhoto>, val maximumCount: Int) : OrderMergeStep {

        /** 目前勾選的張數 */
        public val selectedCount: Int
            get() = photos.count { it.isSelected }
    }
}

/**
 * 挑選步驟的一張照片；畫面依雜湊找到照片檔
 *
 * @property sha256 照片的 SHA-256
 * @property byteCount 照片的位元組數
 * @property isSelected 是否保留
 */
public data class OrderMergePhoto(
    val sha256: String,
    val byteCount: Long,
    val isSelected: Boolean,
)

/** 合併流程要告知使用者的事 */
public enum class OrderMergeNotice {

    /** 讀取訂單失敗，使用者可以重新點選 */
    LOAD_FAILED,

    /** 要合併的訂單已經刪除或不能再合併 */
    SOURCES_CHANGED,
}
