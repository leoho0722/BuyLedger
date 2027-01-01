package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.data.photo.StagedPhotos

/** 由測試決定內容、並記下刪除要求的暫存照片 */
internal class MockStagedPhotos : StagedPhotos {

    /** 還在的暫存照片路徑 */
    val existing = mutableSetOf<String>()

    /** 依序收到的刪除要求 */
    val discarded = mutableListOf<List<String>>()

    /** 刪除時丟出的例外；`null` 代表成功 */
    var discardFailure: Exception? = null

    /**
     * 暫存照片是否還在
     *
     * @param path 暫存檔路徑
     * @return 在 [existing] 裡時是 `true`
     */
    override suspend fun exists(path: String): Boolean = path in existing

    /**
     * 記錄刪除要求
     *
     * @param paths 暫存檔路徑
     */
    override suspend fun discard(paths: List<String>) {
        discarded.add(paths)
        discardFailure?.let { throw it }
    }
}
