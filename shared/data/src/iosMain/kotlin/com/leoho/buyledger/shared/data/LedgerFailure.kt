package com.leoho.buyledger.shared.data

/**
 * 交給平台的失敗原因；不含例外、名稱與欄位的值，可以寫進系統紀錄
 *
 * @property entity 資料表；和特定紀錄無關時是空字串
 * @property reference 訂單或開團的編號；主檔的鍵是使用者取的名稱，一律是空字串
 * @property field 讀不懂或存不進去的欄位；沒有特定欄位時是空字串
 * @property diagnosticCode 供診斷的代碼，見 [PersistenceFailure.diagnosticCode]
 */
public data class LedgerFailure(
    val entity: String,
    val reference: String,
    val field: String,
    val diagnosticCode: String,
)

/**
 * 轉成交給平台的失敗原因
 *
 * 照片毀損記在 `LedgerOrder` 的 `photos` 欄位
 *
 * @return 失敗原因；和訂單或開團的紀錄無關時，[LedgerFailure.reference] 是空字串
 */
public fun PersistenceFailure.toLedgerFailure(): LedgerFailure = when (this) {
    PersistenceFailure.DatabaseUnavailable -> makeLedgerFailure()
    is PersistenceFailure.DataCorruption -> makeLedgerFailure(entity, identifier, field)
    is PersistenceFailure.UnstorableValue -> makeLedgerFailure(entity, identifier, field)
    is PersistenceFailure.PhotoCorruption -> makeLedgerFailure("LedgerOrder", orderId, "photos")
    is PersistenceFailure.PhotoContentMismatch -> makeLedgerFailure()
    is PersistenceFailure.FetchFailed -> makeLedgerFailure()
    is PersistenceFailure.SaveFailed -> makeLedgerFailure()
}

/**
 * 以這個失敗的診斷代碼建立 [LedgerFailure]
 *
 * @param entity 資料表；和特定紀錄無關時是空字串
 * @param identifier 紀錄的編號或名稱；[entity] 在 [entitiesWithGeneratedKeys] 內時才寫進
 *     [LedgerFailure.reference]
 * @param field 讀不懂或存不進去的欄位；沒有特定欄位時是空字串
 * @return 失敗原因
 */
private fun PersistenceFailure.makeLedgerFailure(
    entity: String = "",
    identifier: String = "",
    field: String = "",
) = LedgerFailure(
    entity = entity,
    reference = if (entity in entitiesWithGeneratedKeys) identifier else "",
    field = field,
    diagnosticCode = diagnosticCode,
)

/** 鍵是編號的資料表；沒有列在這裡的都當成使用者取的名稱，新增資料表時才不會洩漏 */
private val entitiesWithGeneratedKeys = setOf("LedgerOrder", "OrderItem", "OrderFeeEntry", "Campaign")
