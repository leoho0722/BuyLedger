package com.leoho.buyledger.shared.data

import java.security.MessageDigest

/**
 * 以 [MessageDigest] 開始計算一份新的 SHA-256
 *
 * @return 還沒有加入任何內容的計算器
 */
internal actual fun startSha256(): Sha256 = object : Sha256 {

    private val digest = MessageDigest.getInstance("SHA-256")

    override fun update(bytes: ByteArray, count: Int) = digest.update(bytes, 0, count)

    override fun finish(): ByteArray = digest.digest()
}
