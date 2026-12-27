package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.experimental.ExperimentalObjCRefinement
import kotlin.native.HiddenFromObjC

/**
 * 讓平台的測試讀回一筆訂單的照片檔，確認寫入的內容與順序
 *
 * 正式的畫面依照片的位置逐張讀取，不使用這個入口
 *
 * @property orders 訂單的讀取
 */
public class LedgerPhotoReader internal constructor(private val orders: OrderRepository) {

    /**
     * 讀取一筆訂單的照片檔
     *
     * @param orderId 訂單編號
     * @return 依顯示順序的照片檔位置，沒有這筆訂單時是空清單；讀取失敗，或有任何一張照片檔不在或大小不符時是
     *     [PhotoPathsReadResult.Failed]
     */
    public suspend fun readPhotoPaths(orderId: String): PhotoPathsReadResult =
        when (val read = orders.fetchOrderPhotos(orderId)) {
            is PersistenceResult.Success -> PhotoPathsReadResult.Loaded(read.value.map { it.path })
            is PersistenceResult.Failure -> PhotoPathsReadResult.Failed("${read.failure}")
        }
}

/**
 * 建立 [LedgerPhotoReader]
 *
 * 建構子與這個函式都不輸出給 Swift，否則資料層的型別會跟著輸出
 *
 * @param orders 訂單的讀取
 * @return 新的 [LedgerPhotoReader]
 */
@OptIn(ExperimentalObjCRefinement::class)
@HiddenFromObjC
public fun makePhotoReader(orders: OrderRepository): LedgerPhotoReader = LedgerPhotoReader(orders)

/** 讀取一筆訂單照片檔的結果 */
public sealed interface PhotoPathsReadResult {

    /**
     * 讀取成功
     *
     * @property paths 照片檔的位置，依顯示的順序
     */
    public data class Loaded(val paths: List<String>) : PhotoPathsReadResult

    /**
     * 讀取失敗
     *
     * @property reason 原因，供測試紀錄使用
     */
    public data class Failed(val reason: String) : PhotoPathsReadResult
}
