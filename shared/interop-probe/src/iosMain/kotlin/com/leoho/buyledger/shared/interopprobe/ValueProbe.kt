package com.leoho.buyledger.shared.interopprobe

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.UByteVar
import kotlinx.cinterop.alloc
import kotlinx.cinterop.allocArray
import kotlinx.cinterop.convert
import kotlinx.cinterop.get
import kotlinx.cinterop.memScoped
import kotlinx.cinterop.ptr
import platform.CoreCrypto.CC_SHA256_CTX
import platform.CoreCrypto.CC_SHA256_DIGEST_LENGTH
import platform.CoreCrypto.CC_SHA256_Final
import platform.CoreCrypto.CC_SHA256_Init
import platform.CoreCrypto.CC_SHA256_Update
import platform.Foundation.NSData
import platform.posix.fclose
import platform.posix.ferror
import platform.posix.fopen
import platform.posix.fread

/** 型別對應，以及字串、二進位內容與大量資料的傳遞 */
public class ValueProbe {

    /** 建立一筆資料；[hasOptionalValues] 為 `false` 時，可為 null 的欄位都沒有值 */
    public fun makeRecord(id: String, hasOptionalValues: Boolean): ProbeRecord = ProbeRecord(
        id = id,
        count = Long.MAX_VALUE,
        position = Int.MIN_VALUE,
        isPaid = true,
        note = "備註".takeIf { hasOptionalValues },
        optionalCount = Long.MIN_VALUE.takeIf { hasOptionalValues },
        kind = ProbeKind.SECOND,
        tags = listOf("a", "b"),
    )

    /** 三種結果各一個 */
    public fun makeOutcomes(): List<ProbeOutcome> = listOf(
        ProbeOutcome.Empty,
        ProbeOutcome.Loaded(listOf(makeRecord("1", hasOptionalValues = false))),
        ProbeOutcome.Failed("failed"),
    )

    /** 有預設值的參數 */
    public fun repeatText(text: String, count: Int = 2): String = text.repeat(count)

    /** 原樣傳回 [text] */
    public fun echo(text: String): String = text

    /** 建立 [count] 筆訂單 */
    public fun makeOrders(count: Int): List<ProbeOrder> = List(count) { index ->
        ProbeOrder(
            id = "order-$index",
            customer = "customer-$index",
            status = "status",
            currency = "JPY",
            dateMillis = index.toLong(),
            items = List(ITEMS_PER_ORDER) { ProbeOrderItem("item-$index-$it", "item", it, "1234.5") },
            itemCost = "1234.5",
            domesticShipping = "60",
            internationalShipping = "0",
            foreignDomesticShipping = "0",
            chargedAmount = "2000",
            cardlessDeductionAmount = "0",
            cardlessSupplementAmount = "0",
            orderSource = "source",
            categories = listOf("category"),
            paymentMethod = "method",
            notes = "",
            reconciliationStatus = "status",
            campaignNames = listOf("campaign"),
            paymentReceiptStatus = "status",
            photoHashes = emptyList(),
            mergedSourceIds = emptyList(),
        )
    }

    /** 收到的訂單共有幾個品項 */
    public fun countItems(orders: List<ProbeOrder>): Int = orders.sumOf { it.items.size }

    /** 回傳 Kotlin 的位元組陣列 */
    public fun makeBytes(): ByteArray = byteArrayOf(1, 2, 3)

    /** 接收 Kotlin 的位元組陣列 */
    public fun countBytes(bytes: ByteArray): Int = bytes.size

    /** 接收 Foundation 的 `NSData` */
    public fun countData(data: NSData): Long = data.length.toLong()

    /** 分段讀取 [path] 的檔案；打不開或讀到一半失敗時回傳 `null` */
    @OptIn(ExperimentalForeignApi::class)
    public fun describeFile(path: String): ProbeFile? {
        val file = fopen(path, "rb") ?: return null
        try {
            return memScoped {
                val hash = alloc<CC_SHA256_CTX>()
                CC_SHA256_Init(hash.ptr)

                val chunk = allocArray<UByteVar>(CHUNK_SIZE)
                var byteCount = 0L
                while (true) {
                    val readCount = fread(chunk, 1.convert(), CHUNK_SIZE.convert(), file)
                    if (readCount.toLong() == 0L) break
                    CC_SHA256_Update(hash.ptr, chunk, readCount.convert())
                    byteCount += readCount.toLong()
                }
                if (ferror(file) != 0) return@memScoped null

                val digest = allocArray<UByteVar>(CC_SHA256_DIGEST_LENGTH)
                CC_SHA256_Final(digest, hash.ptr)
                val sha256 = (0 until CC_SHA256_DIGEST_LENGTH).joinToString("") { digest[it].toHexString() }
                ProbeFile(byteCount, sha256)
            }
        } finally {
            fclose(file)
        }
    }

    private companion object {
        const val ITEMS_PER_ORDER = 3
        const val CHUNK_SIZE = 65_536
    }
}
