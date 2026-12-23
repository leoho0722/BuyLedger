package com.leoho.buyledger.shared.coremodel

/**
 * 訂單的一張照片；只記錄內容的雜湊與大小，照片本身是另外保存的檔案
 *
 * @property sha256 照片內容的 SHA-256，小寫十六進位
 * @property byteCount 照片的大小
 */
public data class PhotoRef(
    val sha256: String,
    val byteCount: Long,
)
