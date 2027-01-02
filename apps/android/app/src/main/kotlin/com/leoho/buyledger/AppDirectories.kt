package com.leoho.buyledger

import com.leoho.buyledger.platform.LedgerPaths
import java.io.File

/**
 * App 自己的檔案所在的位置，每個檔案一個屬性；其他程式碼由這裡取得，不各自組路徑
 *
 * [noBackup] 裡的檔案系統不會備份，也不會轉移到新的裝置。[files] 裡的檔案都會備份，雲端備份另外排除的寫在
 * `res/xml/data_extraction_rules.xml`；雲端備份的上限是 25 MB，新增會變大的檔案時一起排除。Firebase 自己寫入的紀錄
 * 也由那份規則排除
 *
 * @property files 系統會備份的目錄，App 使用 `filesDir`
 * @property noBackup 系統不會備份的目錄，App 使用 `noBackupFilesDir`
 */
data class AppDirectories(val files: File, val noBackup: File) {

    /** 帳本；資料庫會備份到雲端，照片與被移開的帳本不備份到雲端，只在換機時轉移 */
    val ledgerPaths: LedgerPaths
        get() = LedgerPaths(files)

    /** 使用者的偏好設定，例如預設幣別與 App 鎖定，內容由共用模組決定；會備份到雲端 */
    val userPreferences: File
        get() = File(files, "datastore/user.preferences_pb")

    /** 收集紀錄的選擇，和其他設定分開，因為要確定寫進檔案才算數；和 [userPreferences] 一起備份 */
    val telemetryConsent: File
        get() = File(files, "datastore/telemetry-consent")

    /** 偏好設定因為內容毀損而恢復成預設值的紀錄，檔案存在代表還沒告訴使用者；和 [userPreferences] 在同一個目錄，一起備份 */
    val settingsResetRecord: File
        get() = File(files, "datastore/settings-reset")

    /** 還沒做完的移開；不備份，還原之後才不會照著它再移開一次 */
    val ledgerMoveRecord: File
        get() = File(noBackup, "ledger-move.txt")

    /** 連續幾次在開啟帳本的途中結束；不備份，新裝置上的帳本沒有在那裡中斷過 */
    val launchInterruptionCount: File
        get() = File(noBackup, "launch-interruptions.txt")

    /** 開啟過帳本的紀錄，只看檔案存不存在；不備份，還原到新裝置時才會是第一次使用 */
    val ledgerOpenedRecord: File
        get() = File(noBackup, "ledger-opened")
}
