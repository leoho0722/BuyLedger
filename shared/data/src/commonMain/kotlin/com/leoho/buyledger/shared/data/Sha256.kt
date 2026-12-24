package com.leoho.buyledger.shared.data

/** 逐段計算 SHA-256，由各平台的系統函式庫實作 */
internal interface Sha256 {

    /**
     * 把一段內容加進雜湊
     *
     * @param bytes 放內容的緩衝區
     * @param count 從 [bytes] 開頭起要加入的位元組數
     */
    fun update(bytes: ByteArray, count: Int)

    /**
     * 結束計算；呼叫後不可再使用
     *
     * @return 全部內容的雜湊，共 32 個位元組
     */
    fun finish(): ByteArray
}

/**
 * 開始計算一份新的 SHA-256
 *
 * @return 還沒有加入任何內容的計算器
 */
internal expect fun startSha256(): Sha256

/**
 * 一次算出 [bytes] 的 SHA-256
 *
 * @param bytes 要計算的全部內容
 * @return 小寫十六進位的雜湊
 */
internal fun sha256(bytes: ByteArray): String =
    startSha256().apply { update(bytes, bytes.size) }.finish().toHexString()
