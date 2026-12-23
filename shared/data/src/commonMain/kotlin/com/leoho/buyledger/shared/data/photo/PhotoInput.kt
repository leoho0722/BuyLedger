package com.leoho.buyledger.shared.data.photo

/** 寫入訂單時的一張照片 */
public sealed interface PhotoInput {

    /**
     * 沿用已保存的照片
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
 * 讀出的一張照片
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
