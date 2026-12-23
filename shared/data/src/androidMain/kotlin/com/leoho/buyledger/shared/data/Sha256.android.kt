package com.leoho.buyledger.shared.data

import java.security.MessageDigest

internal actual fun startSha256(): Sha256 = object : Sha256 {

    private val digest = MessageDigest.getInstance("SHA-256")

    override fun update(bytes: ByteArray, count: Int) = digest.update(bytes, 0, count)

    override fun finish(): ByteArray = digest.digest()
}
