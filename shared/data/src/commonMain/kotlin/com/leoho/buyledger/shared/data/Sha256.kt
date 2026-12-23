package com.leoho.buyledger.shared.data

/** 逐段計算 SHA-256，由各平台的系統函式庫實作 */
internal interface Sha256 {

    /** 加入 [bytes] 的前 [count] 個位元組 */
    fun update(bytes: ByteArray, count: Int)

    /** 全部內容的雜湊；呼叫後不可再使用 */
    fun finish(): ByteArray
}

/** 開始計算一份新的 SHA-256 */
internal expect fun startSha256(): Sha256

/** [bytes] 的 SHA-256，小寫十六進位 */
internal fun sha256(bytes: ByteArray): String =
    startSha256().apply { update(bytes, bytes.size) }.finish().toHexString()
