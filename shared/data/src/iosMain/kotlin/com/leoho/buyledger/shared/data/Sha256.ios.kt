package com.leoho.buyledger.shared.data

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.addressOf
import kotlinx.cinterop.convert
import kotlinx.cinterop.reinterpret
import kotlinx.cinterop.sizeOf
import kotlinx.cinterop.usePinned
import platform.CoreCrypto.CC_SHA256_CTX
import platform.CoreCrypto.CC_SHA256_DIGEST_LENGTH
import platform.CoreCrypto.CC_SHA256_Final
import platform.CoreCrypto.CC_SHA256_Init
import platform.CoreCrypto.CC_SHA256_Update

/**
 * 以 CommonCrypto 開始計算一份新的 SHA-256
 *
 * @return 還沒有加入任何內容的計算器
 */
@OptIn(ExperimentalForeignApi::class)
internal actual fun startSha256(): Sha256 = object : Sha256 {

    /** 計算到一半的狀態；放在 Kotlin 的陣列裡，讀檔中途失敗時不必另外釋放 */
    private val context = LongArray((sizeOf<CC_SHA256_CTX>().toInt() + Long.SIZE_BYTES - 1) / Long.SIZE_BYTES)

    init {
        context.usePinned { CC_SHA256_Init(it.addressOf(0).reinterpret()) }
    }

    override fun update(bytes: ByteArray, count: Int) {
        if (count == 0) return
        context.usePinned { context ->
            bytes.usePinned { bytes ->
                CC_SHA256_Update(context.addressOf(0).reinterpret(), bytes.addressOf(0), count.convert())
            }
        }
    }

    override fun finish(): ByteArray {
        val digest = ByteArray(CC_SHA256_DIGEST_LENGTH)
        context.usePinned { context ->
            digest.usePinned { digest ->
                CC_SHA256_Final(digest.addressOf(0).reinterpret(), context.addressOf(0).reinterpret())
            }
        }
        return digest
    }
}
