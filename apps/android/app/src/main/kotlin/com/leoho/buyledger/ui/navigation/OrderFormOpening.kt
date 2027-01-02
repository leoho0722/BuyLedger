package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import kotlinx.serialization.Serializable

/** 開啟訂單表單的方式；共用的 [OrderEditSeed] 不能序列化，返回堆疊改存這個型別 */
@Serializable
sealed interface OrderFormOpening {

    /**
     * 新增訂單
     *
     * @property campaignName 預先選好的開團名稱，沒有時為 `null`
     */
    @Serializable
    data class New(val campaignName: String?) : OrderFormOpening

    /**
     * 編輯現有的訂單
     *
     * @property orderId 訂單編號
     */
    @Serializable
    data class Existing(val orderId: String) : OrderFormOpening

    /**
     * 確認兩筆訂單合併後的內容
     *
     * @property primaryId 主訂單編號
     * @property secondaryId 副訂單編號
     * @property keptPhotoHashes 要保留的照片雜湊，依合併後的順序
     */
    @Serializable
    data class Merge(
        val primaryId: String,
        val secondaryId: String,
        val keptPhotoHashes: List<String>,
    ) : OrderFormOpening
}

/**
 * 轉成建立表單 Store 需要的內容
 *
 * @receiver 返回堆疊保存的開啟方式
 * @return 內容相同的 [OrderEditSeed]
 */
fun OrderFormOpening.toSeed(): OrderEditSeed = when (this) {
    is OrderFormOpening.New -> OrderEditSeed.New(campaignName)
    is OrderFormOpening.Existing -> OrderEditSeed.Existing(orderId)
    is OrderFormOpening.Merge -> OrderEditSeed.Merge(primaryId, secondaryId, keptPhotoHashes)
}

/**
 * 轉成可以放進返回堆疊的開啟方式
 *
 * @receiver 共用的 Store 要求開啟表單的內容
 * @return 內容相同的 [OrderFormOpening]；由草稿還原的表單不經過導覽開啟，所以為 `null`
 */
fun OrderEditSeed.toOpening(): OrderFormOpening? = when (this) {
    is OrderEditSeed.New -> OrderFormOpening.New(campaignName)
    is OrderEditSeed.Existing -> OrderFormOpening.Existing(orderId)
    is OrderEditSeed.Merge -> toMergeOpening()
    is OrderEditSeed.Restored -> null
}

/**
 * 轉成確認合併內容的開啟方式
 *
 * @receiver 合併流程選好的兩筆訂單與照片
 * @return 內容相同的開啟方式
 */
internal fun OrderEditSeed.Merge.toMergeOpening(): OrderFormOpening.Merge =
    OrderFormOpening.Merge(primaryId, secondaryId, keptPhotoHashes)
