package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.data.checksum.DatasetReport

/**
 * 帳本的 checksum，以及找出哪幾筆不同所需要的內容，交給平台使用
 *
 * @property checksum 整個帳本的 checksum；有照片毀損時為 `null`
 * @property entities 每一種紀錄的筆數與 checksum，沒有紀錄的種類也列出
 * @property records 每一筆紀錄的雜湊；不含照片毀損的訂單
 * @property controlTotals 依幣別的筆數與金額合計
 * @property damagedPhotos 照片檔不在或內容不符的訂單與照片
 */
public data class RawDatasetReport(
    val checksum: String?,
    val entities: List<RawEntityChecksum>,
    val records: List<RawRecordHash>,
    val controlTotals: List<RawCurrencyTotal>,
    val damagedPhotos: List<RawPhotoReference>,
)

/**
 * 一種紀錄的筆數與 checksum
 *
 * @property entity 紀錄的種類
 * @property recordCount 筆數
 * @property checksum 有照片毀損時，訂單的 checksum 為 `null`
 */
public data class RawEntityChecksum(
    val entity: String,
    val recordCount: Int,
    val checksum: String?,
)

/**
 * 一筆紀錄的雜湊
 *
 * @property entity 紀錄的種類
 * @property key 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
 * @property sha256 這一筆在資料集中那一行的 SHA-256
 */
public data class RawRecordHash(
    val entity: String,
    val key: String,
    val sha256: String,
)

/**
 * 一種幣別的訂單筆數與金額合計
 *
 * @property currency 幣別代碼
 * @property orderCount 訂單筆數
 * @property chargedAmount 收款金額合計，`CanonicalDecimal` 的字串
 * @property itemCost 商品成本合計，`CanonicalDecimal` 的字串
 */
public data class RawCurrencyTotal(
    val currency: String,
    val orderCount: Int,
    val chargedAmount: String,
    val itemCost: String,
)

/**
 * 一筆訂單引用的一張照片
 *
 * @property orderId 訂單編號
 * @property sha256 照片的雜湊
 */
public data class RawPhotoReference(val orderId: String, val sha256: String)

/**
 * 轉成交給平台的報告
 *
 * @return 紀錄種類與幣別換成字串、金額寫成 [CanonicalDecimal] 字串的報告
 */
internal fun DatasetReport.toRawDatasetReport(): RawDatasetReport = RawDatasetReport(
    checksum = checksum,
    entities = entities.map { RawEntityChecksum(it.entity.storedValue, it.recordCount, it.checksum) },
    records = records.map { RawRecordHash(it.entity.storedValue, it.key, it.sha256) },
    controlTotals = controlTotals.map {
        RawCurrencyTotal(
            currency = it.currency.storedValue,
            orderCount = it.orderCount,
            chargedAmount = CanonicalDecimal.format(it.chargedAmount),
            itemCost = CanonicalDecimal.format(it.itemCost),
        )
    },
    damagedPhotos = corruptedPhotos.map { RawPhotoReference(it.orderId, it.sha256) },
)
