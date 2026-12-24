package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import com.leoho.buyledger.shared.data.photo.PhotoStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** 供平台比對帳本內容、檢查資料庫與補回照片 */
public class LedgerInspector internal constructor(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
) {

    private val checksum = DatasetChecksum(handle)
    private val photoStore = PhotoStore(handle)
    private val orders = OrderRepository(handle)

    /** [restorePhoto] 的暫存檔要寫在這個目錄 */
    public val photoStagingDirectory: String
        get() = location.photoStagingDirectory

    /** 讀出整份帳本，只在讀取期間占用資料庫；不讀照片檔 */
    public suspend fun takeSnapshot(): LedgerSnapshotResult = when (val result = checksum.readSnapshot()) {
        is PersistenceResult.Success -> LedgerSnapshotResult.Loaded(LedgerSnapshot(result.value))
        is PersistenceResult.Failure -> LedgerSnapshotResult.Failed(result.failure.toLedgerFailure())
    }

    /**
     * 計算快照的 checksum，不占用資料庫
     *
     * @param damagedPhotos [checkPhotos] 的結果；有內容時相關的訂單不列入雜湊，也沒有整體的 checksum
     */
    public suspend fun report(snapshot: LedgerSnapshot, damagedPhotos: List<RawPhotoReference>): RawDatasetReport =
        withContext(Dispatchers.Default) {
            val corruptedPhotos = damagedPhotos.map { PersistenceFailure.PhotoCorruption(it.orderId, it.sha256) }
            checksum.report(snapshot.dataset, corruptedPhotos).toRawDatasetReport()
        }

    /** 檢查快照引用的照片檔；檢查期間其他讀寫可以進行，之後被換掉或刪除的照片不算毀損 */
    public suspend fun checkPhotos(snapshot: LedgerSnapshot, check: PhotoCheck): PhotoCheckResult =
        when (val result = checksum.checkPhotos(snapshot.dataset, check)) {
            is PersistenceResult.Success ->
                PhotoCheckResult.Checked(result.value.map { RawPhotoReference(it.orderId, it.sha256) })
            is PersistenceResult.Failure -> PhotoCheckResult.Failed(result.failure.toLedgerFailure())
        }

    /**
     * 一筆訂單的照片檔，依顯示的順序；[excludedHashes] 以外有任何一張照片檔不在時失敗
     *
     * @param excludedHashes 已經知道找不到的照片，其餘的照片仍要讀得出來
     */
    public suspend fun fetchPhotos(orderId: String, excludedHashes: List<String>): OrderPhotosReadResult =
        orders.fetchOrderPhotos(orderId, excludedHashes.toSet()).toOrderPhotosReadResult()

    /** 檢查資料庫檔案有沒有毀損 */
    public suspend fun quickCheck(): QuickCheckResult = handle.quickCheck()

    /** 以暫存檔補回遺失或毀損的照片；暫存檔的內容不是 [sha256] 時失敗，不動既有的檔案 */
    public suspend fun restorePhoto(sha256: String, stagingPath: String): LedgerWriteResult =
        photoStore.restore(sha256, stagingPath).toLedgerWriteResult()
}

/** 建立 [LedgerInspector]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
public fun makeLedgerInspector(handle: DatabaseHandle, location: LedgerStorageLocation): LedgerInspector =
    LedgerInspector(handle, location)

/** [LedgerInspector.takeSnapshot] 的結果 */
public sealed interface LedgerSnapshotResult {

    /**
     * 已讀出
     *
     * @property snapshot 讀出的帳本
     */
    public data class Loaded(val snapshot: LedgerSnapshot) : LedgerSnapshotResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : LedgerSnapshotResult
}

/** [LedgerInspector.checkPhotos] 的結果 */
public sealed interface PhotoCheckResult {

    /**
     * 檢查完成
     *
     * @property damagedPhotos 毀損的照片，依訂單再依照片的順序；全部正常時是空清單
     */
    public data class Checked(val damagedPhotos: List<RawPhotoReference>) : PhotoCheckResult

    /**
     * 沒有檢查完，不能判斷照片是否正常
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : PhotoCheckResult
}
