@file:Suppress("ktlint:standard:filename")

package com.leoho.buyledger.shared.data

import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 關閉連線，把整個資料庫目錄改名為 [targetDirectory]，再於原本的位置建立並開啟空的資料庫
 *
 * 不開啟也不讀取被移開的資料庫，所以檔案毀損而打不開時也能使用；資料庫檔、`-wal`、`-shm` 與照片一起移開，不刪除任何檔案。
 *
 * 呼叫的順序：
 * 1. 還沒有畫面使用帳本時，選一個還不存在的 [targetDirectory]，寫進資料庫目錄之外的紀錄
 * 2. 呼叫這個函式
 * 3. 回傳 [MoveLedgerAsideResult.MOVED] 之後才刪除紀錄
 *
 * 每一步都可以重做：App 在任何一步中斷或回傳失敗之後，在開啟資料庫之前以紀錄的 [targetDirectory] 再呼叫一次，
 * 結果和一次完成相同。目標已經存在時不再改名，所以不會移走新建立的資料庫；換成另一個目標時則會再移開一次
 *
 * @param handle 共用資料庫的連線；有沒有開啟都可以
 * @param location 目前的資料庫與照片的位置，照片要在資料庫目錄裡才會一起移開
 * @param targetDirectory 移開後的目錄路徑，要和資料庫目錄在同一個儲存空間；上層目錄不存在時會建立
 * @return 移開的結果；只有 [MoveLedgerAsideResult.MOVED] 時可以讀寫新的資料庫
 */
@LedgerLifecycleApi
public suspend fun moveLedgerAside(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
    targetDirectory: String,
): MoveLedgerAsideResult {
    if (!location.canMoveAside(targetDirectory)) return MoveLedgerAsideResult.DIRECTORY_NOT_MOVED
    if (handle.moveDirectory(location, targetDirectory) is PersistenceResult.Failure) {
        // 改名成功之後，把目錄寫進儲存裝置時仍可能失敗，這時帳本已經不在原本的位置
        val isRenamed = SystemFileSystem.exists(Path(targetDirectory))
        return if (isRenamed) MoveLedgerAsideResult.DATABASE_NOT_CREATED else MoveLedgerAsideResult.DIRECTORY_NOT_MOVED
    }
    val isReady = handle.openOrCreate(location)
    return if (isReady) MoveLedgerAsideResult.MOVED else MoveLedgerAsideResult.DATABASE_NOT_CREATED
}

/** [moveLedgerAside] 的結果；沒有完成時以同一個目標再呼叫一次會接著做 */
public enum class MoveLedgerAsideResult {

    /** 已移開，原本的位置是已開啟的空資料庫 */
    MOVED,

    /** 目錄沒有改名：目標或照片的位置不能用，或檔案系統回報失敗 */
    DIRECTORY_NOT_MOVED,

    /** 已改名，但新的資料庫還不能使用：改名沒有寫進儲存裝置，或建立不出資料庫，例如空間不足 */
    DATABASE_NOT_CREATED,
}

/**
 * 整個資料庫目錄能不能改名為 [targetDirectory]
 *
 * @param targetDirectory 移開後的目錄路徑
 * @return 照片在資料庫目錄裡，而且目標不是資料庫目錄本身或它的內容時為 `true`
 */
private fun LedgerStorageLocation.canMoveAside(targetDirectory: String): Boolean {
    val source = Path(databaseDirectory).toString()
    val target = Path(targetDirectory).toString()
    return photosDirectory.startsWith("$source/") && target != source && !target.startsWith("$source/")
}
