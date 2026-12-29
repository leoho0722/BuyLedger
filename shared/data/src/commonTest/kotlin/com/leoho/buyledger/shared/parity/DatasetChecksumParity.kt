@file:OptIn(LedgerLifecycleApi::class)
@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.DatasetReport
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import com.leoho.buyledger.shared.data.checksum.lines
import com.leoho.buyledger.shared.data.checksum.readDataset
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.data.writeFile
import kotlinx.coroutines.Dispatchers
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.time.Clock

/** 把資料集寫進真實的資料庫與照片目錄，再計算 checksum */
internal object DatasetChecksumParity : SuspendingParitySubject<ParityDataset, DatasetChecksumParity.Expected>(
    ParityDataset.serializer(),
    Expected.serializer(),
) {

    // spectra-scenario: ledger-dataset-checksum / The Kotlin implementation on both targets
    // spectra-scenario: ledger-dataset-checksum / Records are stored in a different physical order
    // spectra-scenario: ledger-dataset-checksum / A note with a tab and a slash
    // spectra-scenario: ledger-dataset-checksum / A vector containing non-ASCII text
    /**
     * 把照片寫進暫存帳本的照片目錄、資料集寫進資料庫後，以 [PhotoCheck.CONTENT] 計算 checksum
     *
     * @param input 對照檔中的資料集
     * @return 帳本的 checksum、各種紀錄與幣別合計的計算結果，以及寫入後讀回的資料集每一行
     * @throws IllegalStateException 有照片檔不在或內容不符時
     */
    override suspend fun compute(input: ParityDataset): Expected {
        val ledger = TemporaryLedger()
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        try {
            handle.create(ledger.location)
            input.photoContents.forEach { (sha256, content) ->
                writeFile("${ledger.location.photosDirectory}/$sha256", content)
            }
            handle.write(input::insertInto).valueOrFail()

            val report = DatasetChecksum(handle).compute(PhotoCheck.CONTENT).valueOrFail()
            check(report.corruptedPhotos.isEmpty()) { "照片毀損：${report.corruptedPhotos}" }
            return Expected(
                report = report,
                serialization = handle.read { it.readDataset().lines().map { line -> line.text } }.valueOrFail(),
            )
        } finally {
            handle.close()
            ledger.delete()
        }
    }

    /**
     * 計算結果在對照檔中的形式，和對照檔的預期結果比對
     *
     * @property serialization 資料集的每一行，不含換行
     * @property checksum 整個帳本的 checksum，有照片毀損時為 `null`
     * @property entities 每一種紀錄的筆數與 checksum
     * @property records 每一筆紀錄的雜湊，不含照片毀損的訂單
     * @property controlTotals 依幣別的訂單筆數與金額合計
     */
    @Serializable
    class Expected(
        private val serialization: List<String>,
        private val checksum: String?,
        private val entities: List<Entity>,
        private val records: List<Record>,
        private val controlTotals: List<Total>,
    ) {

        /**
         * 由計算報告轉成對照檔的形式
         *
         * @param report 帳本的 checksum 與各種紀錄的計算結果
         * @param serialization 資料集的每一行，不含換行
         */
        constructor(report: DatasetReport, serialization: List<String>) : this(
            serialization = serialization,
            checksum = report.checksum,
            entities = report.entities.map { Entity(it.entity.storedValue, it.recordCount, it.checksum) },
            records = report.records.map { Record(it.entity.storedValue, it.key, it.sha256) },
            controlTotals = report.controlTotals.map {
                Total(it.currency.storedValue, it.orderCount, it.chargedAmount, it.itemCost)
            },
        )
    }

    /**
     * 一種紀錄的筆數與 checksum
     *
     * @property entity 紀錄種類的名稱
     * @property recordCount 筆數，包含照片毀損的訂單
     * @property checksum 這種紀錄的 checksum；只有訂單在有照片毀損時為 `null`
     */
    @Serializable
    class Entity(
        private val entity: String,
        private val recordCount: Int,
        private val checksum: String?,
    )

    /**
     * 一筆紀錄的雜湊
     *
     * @property entity 紀錄種類的名稱
     * @property key 紀錄的鍵，訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
     * @property sha256 這一筆在資料集中那一行的 SHA-256，不含換行
     */
    @Serializable
    class Record(
        private val entity: String,
        private val key: String,
        private val sha256: String,
    )

    /**
     * 一種幣別的訂單筆數與金額合計
     *
     * @property currency 訂單的商品幣別代碼
     * @property orderCount 訂單筆數
     * @property chargedAmount 向客戶收取金額的合計，單位是新台幣
     * @property itemCost 商品成本的合計，單位是新台幣
     */
    @Serializable
    class Total(
        private val currency: String,
        private val orderCount: Int,
        private val chargedAmount: BigDecimal,
        private val itemCost: BigDecimal,
    )
}
