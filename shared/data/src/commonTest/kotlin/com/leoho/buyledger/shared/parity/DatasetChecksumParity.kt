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
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 把資料集寫進真實的資料庫與照片目錄，再計算 checksum */
internal object DatasetChecksumParity : SuspendingParitySubject<ParityDataset, DatasetChecksumParity.Expected>(
    ParityDataset.serializer(),
    Expected.serializer(),
) {

    // spectra-scenario: ledger-dataset-checksum / The Kotlin implementation on both targets
    // spectra-scenario: ledger-dataset-checksum / Records are stored in a different physical order
    // spectra-scenario: ledger-dataset-checksum / A note with a tab and a slash
    // spectra-scenario: ledger-dataset-checksum / A vector containing non-ASCII text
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
                serialization = handle.read { database -> database.readDataset().lines().map { it.text } }.valueOrFail(),
            )
        } finally {
            handle.close()
            ledger.delete()
        }
    }

    /** @property serialization 資料集的每一行，不含換行 */
    @Serializable
    class Expected(
        private val serialization: List<String>,
        private val checksum: String?,
        private val entities: List<Entity>,
        private val records: List<Record>,
        private val controlTotals: List<Total>,
    ) {

        constructor(report: DatasetReport, serialization: List<String>) : this(
            serialization = serialization,
            checksum = report.checksum,
            entities = report.entities.map { Entity(it.entity.rawValue, it.recordCount, it.checksum) },
            records = report.records.map { Record(it.entity.rawValue, it.key, it.sha256) },
            controlTotals = report.controlTotals.map {
                Total(it.currency.rawValue, it.orderCount, it.chargedAmount, it.itemCost)
            },
        )
    }

    @Serializable
    class Entity(private val entity: String, private val recordCount: Int, private val checksum: String?)

    @Serializable
    class Record(private val entity: String, private val key: String, private val sha256: String)

    @Serializable
    class Total(
        private val currency: String,
        private val orderCount: Int,
        private val chargedAmount: BigDecimal,
        private val itemCost: BigDecimal,
    )
}
