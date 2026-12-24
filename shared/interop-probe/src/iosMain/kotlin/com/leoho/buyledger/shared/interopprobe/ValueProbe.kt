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

    /**
     * 建立一筆欄位值固定的資料
     *
     * 有值的整數欄位使用型別的最大值或最小值
     *
     * @param id 資料編號
     * @param hasOptionalValues 可為 null 的欄位是否有值
     * @return `kind` 是 [ProbeKind.SECOND] 的資料
     */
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

    /**
     * 建立三種結果
     *
     * @return 依序是 [ProbeOutcome.Empty]、[ProbeOutcome.Loaded] 與 [ProbeOutcome.Failed] 各一個
     */
    public fun makeOutcomes(): List<ProbeOutcome> = listOf(
        ProbeOutcome.Empty,
        ProbeOutcome.Loaded(listOf(makeRecord("1", hasOptionalValues = false))),
        ProbeOutcome.Failed("failed"),
    )

    /**
     * 重複字串，用來驗證有預設值的參數
     *
     * @param text 要重複的字串
     * @param count 重複次數，預設是 2
     * @return [text] 重複 [count] 次的字串
     * @throws IllegalArgumentException [count] 是負數時
     */
    public fun repeatText(text: String, count: Int = 2): String = text.repeat(count)

    /**
     * 原樣傳回收到的字串
     *
     * @param text 要傳遞的字串
     * @return 和 [text] 相同的字串
     */
    public fun echo(text: String): String = text

    /**
     * 建立多筆訂單，除了序號之外內容都相同
     *
     * @param count 訂單筆數
     * @return [count] 筆訂單，每筆有 [ITEMS_PER_ORDER] 個品項，序號從 0 起
     * @throws IllegalArgumentException [count] 是負數時
     */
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

    /**
     * 清點收到的訂單品項
     *
     * @param orders 要清點的訂單
     * @return 所有訂單的品項總數
     */
    public fun countItems(orders: List<ProbeOrder>): Int = orders.sumOf { it.items.size }

    /**
     * 建立 Kotlin 的位元組陣列
     *
     * @return 內容依序是 1、2、3 的陣列
     */
    public fun makeBytes(): ByteArray = byteArrayOf(1, 2, 3)

    /**
     * 接收 Kotlin 的位元組陣列
     *
     * @param bytes 要清點的陣列
     * @return 陣列的位元組數
     */
    public fun countBytes(bytes: ByteArray): Int = bytes.size

    /**
     * 接收 Foundation 的 `NSData`
     *
     * @param data 要清點的資料
     * @return [data] 的位元組數
     */
    public fun countData(data: NSData): Long = data.length.toLong()

    /**
     * 分段讀取檔案，算出大小與雜湊
     *
     * @param path 檔案路徑
     * @return 檔案的位元組數與 SHA-256；打不開或讀到一半失敗時為 `null`
     */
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

    /** [makeOrders] 與 [describeFile] 使用的常數 */
    private companion object {
        /** [makeOrders] 每筆訂單的品項數 */
        const val ITEMS_PER_ORDER = 3

        /** [describeFile] 每次最多讀取的位元組數 */
        const val CHUNK_SIZE = 65_536
    }
}
