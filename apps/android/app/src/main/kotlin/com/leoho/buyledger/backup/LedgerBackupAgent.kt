package com.leoho.buyledger.backup

import android.app.backup.BackupAgent
import android.app.backup.BackupDataInput
import android.app.backup.BackupDataOutput
import android.app.backup.FullBackupDataOutput
import android.os.ParcelFileDescriptor
import com.leoho.buyledger.AppDirectories
import java.io.IOException

/**
 * 系統備份與還原 App 資料時建立的物件，每次備份或還原各建立一個；要備份哪些檔案由 `data_extraction_rules.xml` 決定
 *
 * 執行時沒有 `BuyLedgerApplication`，也沒有共用模組的容器，所以需要的物件都在這裡建立
 */
class LedgerBackupAgent : BackupAgent() {

    /** 這一次的備份 */
    private lateinit var operation: LedgerBackupOperation

    /** 準備這一次的備份或還原 */
    override fun onCreate() {
        super.onCreate()
        val directories = AppDirectories(files = filesDir, noBackup = noBackupFilesDir)
        operation = LedgerBackupOperation(directories.ledgerPaths, directories.ledgerOpenedRecord)
    }

    /**
     * 確認帳本完整之後，交出備份規則包含的檔案；一次備份會呼叫兩次，第一次只計算大小
     *
     * @param data 檔案的目的地
     * @throws LedgerBackupAbortedException 帳本資料庫毀損、沒有內容或不見了時
     * @throws IOException 無法交出檔案時
     */
    @Throws(IOException::class)
    override fun onFullBackup(data: FullBackupDataOutput) {
        operation.backUp { super.onFullBackup(data) }
    }

    /**
     * 鍵值備份使用；App 只備份檔案，系統不會呼叫
     *
     * @param oldState 不使用
     * @param data 不使用
     * @param newState 不使用
     */
    override fun onBackup(
        oldState: ParcelFileDescriptor?,
        data: BackupDataOutput?,
        newState: ParcelFileDescriptor?,
    ) = Unit

    /**
     * 鍵值備份的還原使用；App 只備份檔案，系統不會呼叫
     *
     * @param data 不使用
     * @param appVersionCode 不使用
     * @param newState 不使用
     */
    override fun onRestore(
        data: BackupDataInput?,
        appVersionCode: Int,
        newState: ParcelFileDescriptor?,
    ) = Unit
}
