package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * 供平台比對帳本內容與檢查資料庫
 *
 * @property handle 共用資料庫連線的擁有者
 */
public class LedgerInspector internal constructor(private val handle: DatabaseHandle) {

    /** 讀出快照、檢查照片與計算 checksum */
    private val checksum = DatasetChecksum(handle)

    /**
     * 讀出整份帳本，只在讀取期間占用資料庫；不讀照片檔
     *
     * @return 成功時是帳本的快照，失敗時帶有原因
     */
    public suspend fun takeSnapshot(): LedgerSnapshotResult = when (val result = checksum.readSnapshot()) {
        is PersistenceResult.Success -> LedgerSnapshotResult.Loaded(LedgerSnapshot(result.value))
        is PersistenceResult.Failure -> LedgerSnapshotResult.Failed(result.failure.toLedgerFailure())
    }

    /**
     * 計算快照的 checksum，不占用資料庫
     *
     * @param snapshot 要計算的快照
     * @param damagedPhotos [checkPhotos] 的結果；有內容時相關的訂單不列入雜湊，也沒有整體的 checksum
     * @return checksum、逐筆雜湊與金額合計
     */
    public suspend fun report(snapshot: LedgerSnapshot, damagedPhotos: List<RawPhotoReference>): RawDatasetReport =
        withContext(Dispatchers.Default) {
            val corruptedPhotos = damagedPhotos.map { PersistenceFailure.PhotoCorruption(it.orderId, it.sha256) }
            checksum.report(snapshot.dataset, corruptedPhotos).toRawDatasetReport()
        }

    /**
     * 檢查快照引用的照片檔；檢查期間其他讀寫可以進行，之後被換掉或刪除的照片不算毀損
     *
     * @param snapshot 要檢查的快照
     * @param check 怎麼檢查照片檔
     * @return 檢查完成時是毀損的照片；沒有檢查完時帶有原因
     */
    public suspend fun checkPhotos(snapshot: LedgerSnapshot, check: PhotoCheck): PhotoCheckResult =
        when (val result = checksum.checkPhotos(snapshot.dataset, check)) {
            is PersistenceResult.Success ->
                PhotoCheckResult.Checked(result.value.map { RawPhotoReference(it.orderId, it.sha256) })

            is PersistenceResult.Failure -> PhotoCheckResult.Failed(result.failure.toLedgerFailure())
        }

    /**
     * 檢查資料庫檔案有沒有毀損
     *
     * @return 檢查結果；沒有檢查完時是 [IntegrityCheckResult.NOT_COMPLETED]
     */
    public suspend fun checkIntegrity(): IntegrityCheckResult = handle.checkIntegrity()
}

/**
 * 建立 [LedgerInspector]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫連線的擁有者
 * @return 新的 [LedgerInspector]
 */
public fun makeLedgerInspector(handle: DatabaseHandle): LedgerInspector = LedgerInspector(handle)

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
