package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 開啟共用資料庫與讀取遷移狀態的單元測試 */
class MigrationLedgerTest {

    /** 驗證還沒有共用資料庫時 `open` 回傳 `Missing`，讀不到狀態，而且不建立任何檔案 */
    @Test
    fun open_還沒有共用資料庫_不建立任何檔案() = runTest {
        withTestLedger {
            // When
            val result = ledger.open()

            // Then
            assertEquals(OpenLedgerResult.Missing, result)
            assertNull(ledger.status())
            assertFalse(fileExists(root))
        }
    }

    /** 驗證關閉後的共用資料庫可以重新開啟，已經開著時再開一次也回傳 `Opened`，之後讀得出剛建立時的狀態 */
    @Test
    fun open_已有共用資料庫_可以讀取狀態() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            handle.close()
            assertNull(ledger.status())

            // When
            val results = List(2) { ledger.open() }

            // Then
            assertEquals(listOf(OpenLedgerResult.Opened, OpenLedgerResult.Opened), results)
            assertEquals(emptyStatus, status())
        }
    }

    /** 驗證檔案不是資料庫時 `open` 回傳 `Unreadable` 與非空的診斷代碼，讀不到狀態 */
    @Test
    fun open_檔案不是資料庫_回傳unreadable與診斷代碼() = runTest {
        withTestLedger {
            // Given
            writeFile("${location.databaseDirectory}/BuyLedger-shared.db", "not a database".repeat(100))

            // When
            val result = ledger.open()

            // Then
            assertTrue(assertIs<OpenLedgerResult.Unreadable>(result).diagnosticCode.isNotEmpty())
            assertNull(ledger.status())
        }
    }

    /** 驗證資料庫檔案沒有內容但有照片時，`open` 仍回傳 `Missing`，匯入可以接著建立資料庫 */
    @Test
    fun open_檔案沒有內容但有照片_回傳missing而且可以匯入() = runTest {
        withTestLedger {
            // Given
            writeFile("${location.databaseDirectory}/BuyLedger-shared.db", "")
            writeFile("${location.photosDirectory}/photo", "photo")

            // When
            val result = ledger.open()
            val outcome = makeSession().begin()

            // Then
            assertEquals(OpenLedgerResult.Missing, result)
            assertNull(outcome)
        }
    }

    /** 驗證沒有資料庫檔案但有照片時，`open` 仍回傳 `Missing`，匯入可以接著建立資料庫 */
    @Test
    fun open_沒有檔案但有照片_回傳missing而且可以匯入() = runTest {
        withTestLedger {
            // Given
            writeFile("${location.photosDirectory}/photo", "photo")

            // When
            val result = ledger.open()
            val outcome = makeSession().begin()

            // Then
            assertEquals(OpenLedgerResult.Missing, result)
            assertNull(outcome)
        }
    }

    /** 驗證檔案的 schema 版本比目前支援的版本新時，`open` 回傳 `NewerSchema` 與檔案的版本 */
    @Test
    fun open_schema版本較新_回傳newerSchema與檔案的版本() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            handle.close()
            overwriteSchemaVersion(99)

            // When
            val result = ledger.open()

            // Then
            assertEquals(OpenLedgerResult.NewerSchema(version = 99), result)
        }
    }

    /** 驗證完成、切換或改回的時間讀不懂時整份狀態讀不出來，匯入結果讀不懂時當作沒有值 */
    @Test
    fun status_完成切換或改回的時間或匯入結果讀不懂_前者整份讀不出來而後者當作沒有值() = runTest {
        withTestLedger {
            assertNull(makeSession().begin())
            val keys = listOf(
                MigrationMetaKey.IMPORT_COMPLETED_AT,
                MigrationMetaKey.PRIMARY_SWITCHED_AT,
                MigrationMetaKey.LANDED_AT,
            )
            for (key in keys) {
                // Given
                state.update(mapOf(key to "unknown")).valueOrFail()

                // When / Then
                assertNull(ledger.status(), "$key")
                state.update(mapOf(key to "7")).valueOrFail()
            }
            state.update(mapOf(MigrationMetaKey.IMPORT_LAST_OUTCOME to "addedLater")).valueOrFail()
            val expected = emptyStatus.copy(
                importCompletedAtEpochMillis = 7,
                primarySwitchedAtEpochMillis = 7,
                landedAtEpochMillis = 7,
                lastMatchedAtEpochMillis = 7,
            )
            assertEquals(expected, status())
        }
    }

    /** 驗證退役的三個時間、等待重建的標記與之前的版本沒有完成的寫回都讀得出來 */
    @Test
    fun status_退役重建與寫回的紀錄_讀得到每一項() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state
                .update(
                    mapOf(
                        MigrationMetaKey.WRITE_BACK_STOPPED_AT to "1",
                        MigrationMetaKey.LEGACY_STORE_RETIRED_AT to "2",
                        MigrationMetaKey.LEGACY_DATA_THROUGH to "3",
                        MigrationMetaKey.SHADOW_REBUILD_PENDING to "",
                        MigrationMetaKey.LANDING_BACKUP_NAME to "backup",
                    ),
                ).valueOrFail()

            // When
            val status = status()

            // Then
            val expected = emptyStatus.copy(
                retirement = LegacyStoreRetirement(1, 2, 3),
                isRebuildPending = true,
                unfinishedLanding = UnfinishedLanding("backup"),
            )
            assertEquals(expected, status)
        }
    }

    /** 驗證退役的時間缺少或讀不懂任何一個時當作沒有退役紀錄，狀態仍然讀得出來 */
    @Test
    fun status_退役的時間不完整_當作沒有退役紀錄() = runTest {
        val keys = listOf(
            MigrationMetaKey.WRITE_BACK_STOPPED_AT,
            MigrationMetaKey.LEGACY_STORE_RETIRED_AT,
            MigrationMetaKey.LEGACY_DATA_THROUGH,
        )
        withTestLedger {
            assertNull(makeSession().begin())
            for (key in keys) {
                for (value in listOf(null, "unknown")) {
                    // Given
                    state.update(keys.associateWith { "1" } + (key to value)).valueOrFail()

                    // When
                    val status = status()

                    // Then
                    assertEquals(emptyStatus, status, "$key $value")
                }
            }
        }
    }

    /** 驗證沒有完成的寫回只要留下次數、備份名稱或停下的原因其中一個就讀得出來 */
    @Test
    fun status_寫回只留下其中一個鍵_當作沒有完成() = runTest {
        val cases = listOf(
            MigrationMetaKey.LANDING_ATTEMPT_COUNT to null,
            MigrationMetaKey.LANDING_BACKUP_NAME to "1",
            MigrationMetaKey.LANDING_STOP to null,
        )
        withTestLedger {
            assertNull(makeSession().begin())
            for ((key, backupName) in cases) {
                // Given
                state.update(mapOf(key to "1")).valueOrFail()

                // When
                val landing = status().unfinishedLanding

                // Then
                assertEquals(UnfinishedLanding(backupName), landing, "$key")
                state.update(mapOf(key to null)).valueOrFail()
            }
        }
    }

    /** 驗證最近一次相同的時間取匯入、對齊、比對與切換中最晚的一個，不採用沒有比對過或結果不同的時間 */
    @Test
    fun status_各種確認過相同的時間_取最晚的一個() = runTest {
        val importedOnly = mapOf(MigrationMetaKey.IMPORT_COMPLETED_AT to "100")
        val cases = listOf(
            emptyMap<MigrationMetaKey, String>() to null,
            importedOnly to 100L,
            importedOnly + (MigrationMetaKey.ALIGNMENT_LAST_AT to "300") to 300L,
            importedOnly + (MigrationMetaKey.ALIGNMENT_LAST_AT to "unknown") to 100L,
            importedOnly + (MigrationMetaKey.SHADOW_LAST_CHECK_AT to "300") to 100L,
            importedOnly + lastCheck("300", "matched") to 300L,
            importedOnly + lastCheck("300", "mismatched") to 100L,
            importedOnly + lastCheck("300", "resultMismatched") to 100L,
            importedOnly + (MigrationMetaKey.PRIMARY_SWITCHED_AT to "300") to 100L,
            importedOnly + comparedSwitch("300") to 300L,
            importedOnly + comparedSwitch("200") + lastCheck("300", "matched") to 300L,
            importedOnly + comparedSwitch("300") + lastCheck("200", "matched") to 300L,
        )
        withTestLedger {
            assertNull(makeSession().begin())
            val keys = cases.flatMap { it.first.keys }.toSet()
            for ((values, expected) in cases) {
                // Given
                state.update(keys.associateWith { values[it] }).valueOrFail()

                // When
                val lastMatchedAt = status().lastMatchedAtEpochMillis

                // Then
                assertEquals(expected, lastMatchedAt, "$values")
            }
        }
    }

    /** 驗證連續失敗次數讀不懂時當作 0 */
    @Test
    fun status_失敗次數讀不懂_當成沒有失敗過() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(mapOf(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to "unknown")).valueOrFail()

            // When
            val status = status()

            // Then
            assertEquals(0, status.importConsecutiveFailures)
        }
    }

    /** 驗證匯入之後刪除訂單，目前的筆數跟著改變，匯入時的筆數仍是當時的內容 */
    @Test
    fun status_匯入之後刪除訂單_匯入時的筆數不變() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            assertEquals(ImportOutcome.COMPLETED, import(content, source))

            // When
            orders.removeOrder("A2").valueOrFail()

            // Then
            assertEquals(content.counts.copy(orders = 1), status().recordCounts)
            assertEquals(content.counts, status().importedRecordCounts)
        }
    }

    /** 驗證匯入時的筆數少了一種或讀不懂時只有它當作沒有，狀態仍然讀得出來 */
    @Test
    fun status_匯入時的筆數不完整_只有它當作沒有() = runTest {
        val complete = listOf(
            "category",
            "paymentMethod",
            "orderSource",
            "reconciliationStatus",
            "feeItem",
            "campaign",
            "campaignReminderLink",
            "order",
        ).joinToString(",", prefix = "{", postfix = "}") { "\"$it\":3" }
        val cases = listOf(
            complete to LedgerRecordCounts(3, 3, 3, 3, 3, 3, 3, 3),
            complete.replace("\"order\":3", "\"order\":-1") to null,
            complete.replace("\"order\":3", "\"order\":99999999999") to null,
            complete.replace(",\"order\":3", "") to null,
            "unknown" to null,
        )
        withTestLedger {
            assertNull(makeSession().begin())
            for ((value, expected) in cases) {
                // Given
                state.update(mapOf(MigrationMetaKey.IMPORT_ENTITY_COUNTS to value)).valueOrFail()

                // When
                val status = status()

                // Then
                assertEquals(emptyStatus.copy(importedRecordCounts = expected), status, value)
            }
        }
    }

    /** 驗證切換的時間與改回的時間各自讀出，互不影響 */
    @Test
    fun status_切換與改回的時間不同_各自回傳() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state
                .update(
                    mapOf(MigrationMetaKey.PRIMARY_SWITCHED_AT to "2000", MigrationMetaKey.LANDED_AT to "3000"),
                ).valueOrFail()

            // When
            val status = status()

            // Then
            assertEquals(2_000L to 3_000L, status.primarySwitchedAtEpochMillis to status.landedAtEpochMillis)
        }
    }

    /** 驗證資料庫沒有開啟時寫入問題回傳 `false`，開啟之後才寫得進去 */
    @Test
    fun addIssues_資料庫沒有開啟_回傳沒有寫入() = runTest {
        withTestLedger {
            // Given
            val findings = listOf(MigrationFinding("code", "", "", ""))

            // When / Then
            assertFalse(ledger.addIssues(findings))
            assertNull(makeSession().begin())
            assertTrue(ledger.addIssues(findings))
            assertEquals(listOf("code"), status().issues.map { it.code })
        }
    }

    /** 驗證匯入完成之前不清理照片，完成之後才清掉超過保留期限且沒有訂單使用的照片 */
    @Test
    fun cleanUpPhotos_匯入完成之前與之後_只在完成之後清理() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val session = makeSession()
            assertNull(session.begin())
            assertNull(append(session, content))
            assertNull(session.appendPhoto("A1", 2, stagePhoto("unused")))
            storedPhotoNames().forEach { ageFile("${location.photosDirectory}/$it", days = 8) }

            // When
            val isCleanedBeforeImport = ledger.cleanUpPhotos()
            val photosBeforeImport = storedPhotoNames()
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            val isCleanedAfterImport = ledger.cleanUpPhotos()

            // Then
            assertFalse(isCleanedBeforeImport)
            assertEquals(3, photosBeforeImport.size)
            assertTrue(isCleanedAfterImport)
            assertEquals(2, storedPhotoNames().size)
            assertNotNull(status().importCompletedAtEpochMillis)
        }
    }

    /** 驗證新安裝與以空白帳本開始的資料庫沒有匯入過，也會清理照片 */
    @Test
    fun cleanUpPhotos_只有其他完成標記_執行清理() = runTest {
        val markers: List<suspend MigrationLedger.() -> Boolean> =
            listOf({ markLegacyStoreAbsent() }, { markStartedEmpty() })
        for (mark in markers) {
            withTestLedger {
                // Given
                assertTrue(ledger.openOrCreate())
                assertFalse(ledger.cleanUpPhotos())
                assertTrue(ledger.mark())

                // When
                val isCleaned = ledger.cleanUpPhotos()

                // Then
                assertTrue(isCleaned)
            }
        }
    }

    // spectra-scenario: primary-store-switch / A new installation
    /** 驗證還沒有共用資料庫時建立空的，之後記下的完成標記是現在的時間 */
    @Test
    fun openOrCreate_還沒有共用資料庫_建立之後可以記下完成標記() = runTest {
        withTestLedger {
            // When
            val isOpen = ledger.openOrCreate()

            // Then
            assertTrue(isOpen)
            assertEquals(emptyStatus, status())
            assertTrue(ledger.markLegacyStoreAbsent())
            assertTrue(ledger.markStartedEmpty())
            val nowMillis = now.toEpochMilliseconds()
            assertEquals(nowMillis, status().legacyStoreAbsentAtEpochMillis)
            assertEquals(nowMillis, status().startedEmptyAtEpochMillis)
        }
    }

    /** 驗證已經記過的完成標記保留原本的時間 */
    @Test
    fun markLegacyStoreAbsent_已經記過_保留原本的時間() = runTest {
        withTestLedger {
            // Given
            assertTrue(ledger.openOrCreate())
            state
                .update(
                    mapOf(MigrationMetaKey.LEGACY_STORE_ABSENT to "100", MigrationMetaKey.STARTED_EMPTY_AT to "200"),
                ).valueOrFail()

            // When
            val isMarked = ledger.markLegacyStoreAbsent() && ledger.markStartedEmpty()

            // Then
            assertTrue(isMarked)
            assertEquals(100L, status().legacyStoreAbsentAtEpochMillis)
            assertEquals(200L, status().startedEmptyAtEpochMillis)
        }
    }

    /** 驗證檔案不是資料庫時不覆寫，回傳不能讀寫，完成標記也寫不進去 */
    @Test
    fun openOrCreate_檔案不是資料庫_不覆寫檔案() = runTest {
        withTestLedger {
            // Given
            val databasePath = "${location.databaseDirectory}/BuyLedger-shared.db"
            val damaged = "not a database".repeat(100)
            writeFile(databasePath, damaged)

            // When
            val isOpen = ledger.openOrCreate()

            // Then
            assertFalse(isOpen)
            assertFalse(ledger.markLegacyStoreAbsent())
            assertFalse(ledger.markStartedEmpty())
            assertEquals(damaged, readFile(databasePath))
        }
    }

    /**
     * 最近一次比對的時間與結果
     *
     * @param time 比對的時間
     * @param result 寫進遷移狀態的結果代碼
     * @return 要寫入的鍵與值
     */
    private fun lastCheck(time: String, result: String) = mapOf(
        MigrationMetaKey.SHADOW_LAST_CHECK_AT to time,
        MigrationMetaKey.SHADOW_LAST_CHECK_RESULT to result,
    )

    /**
     * 比對過的切換
     *
     * @param time 切換的時間
     * @return 要寫入的鍵與值
     */
    private fun comparedSwitch(time: String) = mapOf(
        MigrationMetaKey.PRIMARY_SWITCHED_AT to time,
        MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM to "checksum",
    )
}
