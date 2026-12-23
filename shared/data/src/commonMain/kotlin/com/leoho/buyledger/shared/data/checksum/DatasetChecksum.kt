package com.leoho.buyledger.shared.data.checksum

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.photo.PhotoFiles
import com.leoho.buyledger.shared.data.sha256
import com.leoho.buyledger.shared.data.startSha256

/** 計算 checksum 時怎麼檢查照片檔 */
public enum class PhotoCheck {

    /** 檔案存在而且大小相符；每天的比對使用 */
    SIZE,

    /** 重新讀取每個檔案計算雜湊；匯入完成與切換資料庫之前使用 */
    CONTENT,
}

/** 計算共用資料庫的 checksum；兩個資料庫的結果相同，代表每一筆紀錄的每個欄位都相同 */
public class DatasetChecksum(private val handle: DatabaseHandle) {

    /** 讀取全部紀錄並計算；照片毀損不算失敗，列在 [DatasetReport.corruptedPhotos] */
    public suspend fun compute(photoCheck: PhotoCheck): PersistenceResult<DatasetReport> =
        handle.readPhotos { database, photos ->
            val dataset = database.readDataset()
            makeReport(dataset, corruptedPhotos(dataset, photos, photoCheck))
        }

    private fun corruptedPhotos(
        dataset: LedgerDataset,
        files: PhotoFiles,
        photoCheck: PhotoCheck,
    ): List<PersistenceFailure.PhotoCorruption> {
        // 多筆訂單共用的照片只讀一次
        val isIntact = dataset.orders.flatMap { it.photos }.distinct()
            .associateWith { files.isStored(it, verifiesContent = photoCheck == PhotoCheck.CONTENT) }
        return dataset.orders.flatMap { order ->
            order.photos.distinct().filterNot(isIntact::getValue)
                .map { PersistenceFailure.PhotoCorruption(order.id, it.sha256) }
        }
    }
}

/** 計算 [dataset] 的 checksum；[corruptedPhotos] 有內容時，相關的訂單不列入雜湊，也沒有整體的 checksum */
internal fun makeReport(
    dataset: LedgerDataset,
    corruptedPhotos: List<PersistenceFailure.PhotoCorruption> = emptyList(),
): DatasetReport {
    val lines = dataset.lines()
    val corruptedOrderIds = corruptedPhotos.map { it.orderId }.toSet()
    return DatasetReport(
        checksum = if (corruptedPhotos.isEmpty()) checksum(lines) else null,
        entities = DatasetEntity.entries.map { entity ->
            val entityLines = lines.filter { it.entity == entity }
            val isCorrupted = entity == DatasetEntity.ORDER && corruptedPhotos.isNotEmpty()
            EntityChecksum(entity, entityLines.size, if (isCorrupted) null else checksum(entityLines))
        },
        records = lines
            .filterNot { it.entity == DatasetEntity.ORDER && it.key in corruptedOrderIds }
            .map { RecordHash(it.entity, it.key, sha256(it.text.encodeToByteArray())) },
        controlTotals = dataset.orders.groupBy { it.currency }
            .map { (currency, orders) ->
                CurrencyTotal(
                    currency = currency,
                    orderCount = orders.size,
                    chargedAmount = orders.fold(BigDecimal.ZERO) { total, order -> total + order.chargedAmount },
                    itemCost = orders.fold(BigDecimal.ZERO) { total, order -> total + order.itemCost },
                )
            }
            .sortedWith { a, b -> compareCodePoints(a.currency.rawValue, b.currency.rawValue) },
        corruptedPhotos = corruptedPhotos,
    )
}

/** 每一行都以換行結尾，再計算全部內容的 SHA-256；沒有任何一行時是空內容的雜湊 */
private fun checksum(lines: List<DatasetLine>): String {
    val sha256 = startSha256()
    for (line in lines) {
        val bytes = "${line.text}\n".encodeToByteArray()
        sha256.update(bytes, bytes.size)
    }
    return sha256.finish().toHexString()
}
