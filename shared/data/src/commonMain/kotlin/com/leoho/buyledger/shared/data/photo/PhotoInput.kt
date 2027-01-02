package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef

/** 寫入訂單時的一張照片 */
public sealed interface PhotoInput {

    /**
     * 沿用已保存的照片；有訂單引用它時檔案不必存在，遺失的照片才不會讓整筆訂單存不了
     *
     * @property sha256 照片的雜湊
     */
    public data class Stored(val sha256: String) : PhotoInput

    /**
     * 新的照片，已經由平台寫成暫存檔，直接放在
     * [com.leoho.buyledger.shared.data.LedgerStorageLocation.photoStagingDirectory]；在其他位置的檔案一律失敗
     *
     * 寫入成功後暫存檔會被移走；失敗時留在原處，可以用同一個路徑再試一次
     *
     * @property path 暫存檔的路徑
     */
    public data class Staged(val path: String) : PhotoInput
}

/**
 * 訂單的一張照片，不論檔案在不在都會列出
 *
 * @property photo 紀錄的雜湊與大小
 * @property path 照片檔的路徑；檔案不在或大小和紀錄不符時為 `null`
 */
public data class OrderPhotoFile(val photo: PhotoRef, val path: String?)

/**
 * 讀出的一張照片，檔案確定存在
 *
 * @property sha256 照片的雜湊
 * @property byteCount 照片的大小
 * @property path 照片檔的路徑，由平台自己讀取
 */
public data class PhotoFile(
    val sha256: String,
    val byteCount: Long,
    val path: String,
)
