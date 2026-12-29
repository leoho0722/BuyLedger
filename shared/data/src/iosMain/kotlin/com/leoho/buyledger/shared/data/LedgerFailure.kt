package com.leoho.buyledger.shared.data

/**
 * 交給平台的失敗原因；不含例外、名稱與欄位的值，可以寫進遷移紀錄
 *
 * @property kind 失敗的種類
 * @property entity 資料表；和特定紀錄無關時是空字串
 * @property reference 訂單或開團的編號；主檔的鍵是使用者取的名稱，一律是空字串
 * @property field 讀不懂或存不進去的欄位；沒有特定欄位時是空字串
 * @property diagnosticCode 供診斷的代碼，見 [PersistenceFailure.diagnosticCode]
 */
public data class LedgerFailure(
    val kind: LedgerFailureKind,
    val entity: String,
    val reference: String,
    val field: String,
    val diagnosticCode: String,
)

/** [LedgerFailure] 的種類，和 [PersistenceFailure] 一一對應 */
public enum class LedgerFailureKind {

    /** 資料庫沒有開啟，或已經關閉 */
    DATABASE_UNAVAILABLE,

    /** 保存的內容或交進來的值讀不懂 */
    DATA_CORRUPTION,

    /** 要寫入的數值超出能保存的範圍 */
    UNSTORABLE_VALUE,

    /** 照片檔不在，或大小和紀錄不符 */
    PHOTO_CORRUPTION,

    /** 補回照片時交出的檔案不是要補的那一張 */
    PHOTO_CONTENT_MISMATCH,

    /** 讀取失敗 */
    FETCH_FAILED,

    /** 寫入失敗；沒有寫入任何資料 */
    SAVE_FAILED,
}

/**
 * 轉成交給平台的失敗原因
 *
 * 照片毀損記在 `LedgerOrder` 的 `photos` 欄位
 *
 * @return 失敗原因；和訂單或開團的紀錄無關時，[LedgerFailure.reference] 是空字串
 */
public fun PersistenceFailure.toLedgerFailure(): LedgerFailure = when (this) {
    PersistenceFailure.DatabaseUnavailable -> makeLedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE)

    is PersistenceFailure.DataCorruption ->
        makeLedgerFailure(LedgerFailureKind.DATA_CORRUPTION, entity, identifier, field)

    is PersistenceFailure.UnstorableValue ->
        makeLedgerFailure(LedgerFailureKind.UNSTORABLE_VALUE, entity, identifier, field)

    is PersistenceFailure.PhotoCorruption ->
        makeLedgerFailure(LedgerFailureKind.PHOTO_CORRUPTION, "LedgerOrder", orderId, "photos")

    is PersistenceFailure.PhotoContentMismatch -> makeLedgerFailure(LedgerFailureKind.PHOTO_CONTENT_MISMATCH)

    is PersistenceFailure.FetchFailed -> makeLedgerFailure(LedgerFailureKind.FETCH_FAILED)

    is PersistenceFailure.SaveFailed -> makeLedgerFailure(LedgerFailureKind.SAVE_FAILED)
}

/**
 * 以這個失敗的診斷代碼建立 [LedgerFailure]
 *
 * @param kind 失敗的種類
 * @param entity 資料表；和特定紀錄無關時是空字串
 * @param identifier 紀錄的編號或名稱；[entity] 在 [entitiesWithGeneratedKeys] 內時才寫進
 *     [LedgerFailure.reference]
 * @param field 讀不懂或存不進去的欄位；沒有特定欄位時是空字串
 * @return 失敗原因
 */
private fun PersistenceFailure.makeLedgerFailure(
    kind: LedgerFailureKind,
    entity: String = "",
    identifier: String = "",
    field: String = "",
) = LedgerFailure(
    kind = kind,
    entity = entity,
    reference = if (entity in entitiesWithGeneratedKeys) identifier else "",
    field = field,
    diagnosticCode = diagnosticCode,
)

/** 鍵是編號的資料表；沒有列在這裡的都當成使用者取的名稱，新增資料表時才不會洩漏 */
private val entitiesWithGeneratedKeys = setOf("LedgerOrder", "OrderItem", "OrderFeeEntry", "Campaign")
