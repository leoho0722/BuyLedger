package com.leoho.buyledger

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 App 自己的檔案所在的位置；改變位置會讓已經安裝的 App 找不到原本的檔案 */
class AppDirectoriesTest {

    /** 驗證還原後不可以沿用的檔案在不備份的目錄，其他檔案在會備份的目錄 */
    @Test
    fun files_兩個目錄_依備份方式分開() {
        // Given
        val directories = AppDirectories(files = File("/files"), noBackup = File("/no_backup"))

        // When
        val paths = listOf(
            directories.ledgerPaths.databaseDirectory,
            directories.userPreferences,
            directories.telemetryConsent,
            directories.settingsResetRecord,
            directories.ledgerMoveRecord,
            directories.launchInterruptionCount,
            directories.ledgerOpenedRecord,
        ).map { it.invariantSeparatorsPath }

        // Then
        val expected = listOf(
            "/files/BuyLedger-shared",
            "/files/datastore/user.preferences_pb",
            "/files/datastore/telemetry-consent",
            "/files/datastore/settings-reset",
            "/no_backup/ledger-move.txt",
            "/no_backup/launch-interruptions.txt",
            "/no_backup/ledger-opened",
        )
        assertEquals(expected, paths)
    }
}
