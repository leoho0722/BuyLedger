package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.RawReminderLink
import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest

/** 匯入流程的單元測試，使用真實的資料庫檔案與照片檔 */
class LegacyImportSessionTest {

    // spectra-scenario: legacy-store-import / A successful import
    @Test
    fun finish_兩邊內容相同_記下完成與來源() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val session = makeSession()
            assertNull(session.begin())
            assertNull(append(session, content))

            // When
            val outcome = session.finish(source, appVersion = "2.7.0 (431)")

            // Then
            assertEquals(ImportOutcome.COMPLETED, outcome)
            val expected = emptyStatus.copy(
                importCompletedAtEpochMillis = now.toEpochMilliseconds(),
                importLastOutcome = ImportOutcome.COMPLETED,
                recordCounts = content.counts,
            )
            assertEquals(expected, status())
            val values = state.values().valueOrFail()
            assertEquals(source.checksum, values[MigrationMetaKey.IMPORT_SOURCE_CHECKSUM])
            assertEquals("2.7.0 (431)", values[MigrationMetaKey.IMPORT_APP_VERSION])
            assertEquals(
                """{"category":2,"paymentMethod":1,"orderSource":1,"reconciliationStatus":1,"feeItem":1,""" +
                    """"campaign":1,"campaignReminderLink":1,"order":2}""",
                values[MigrationMetaKey.IMPORT_ENTITY_COUNTS],
            )
            // 兩筆訂單共用的照片只存一份
            assertEquals(2, storedPhotoNames().size)
            val photos = OrderRepository(handle).fetchOrderPhotos("A1").valueOrFail()
            assertEquals(listOf("photo one", "photo two"), photos.map { readFile(it.path) })
        }
    }

    @Test
    fun finish_沒有任何紀錄_也算完成() = runTest {
        val content = TestImport(
            emptyList(), emptyList(), emptyList(), emptyList(), emptyList(), emptyList(), emptyList(), emptyList(),
            photos = emptyMap(),
        )
        val source = content.source()
        withTestLedger {
            // When / Then
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            assertEquals(emptyCounts, status().recordCounts)
        }
    }

    @Test
    fun finish_兩邊內容不同_清空帳本並記下不同的紀錄() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val imported = content.copy(
                categories = listOf("Category A", "Category C"),
                orders = content.orders.map { if (it.id == "A2") it.copy(notes = "changed") else it },
            )

            // When
            val outcome = import(imported, source)

            // Then
            assertEquals(ImportOutcome.CHECKSUM_MISMATCH, outcome)
            val status = status()
            assertEquals(emptyCounts, status.recordCounts)
            assertNull(status.importCompletedAtEpochMillis)
            assertEquals(ImportOutcome.CHECKSUM_MISMATCH, status.importLastOutcome)
            assertEquals(1, status.importConsecutiveFailures)
            assertEquals(setOf("checksumMismatch"), status.issues.map { it.code }.toSet())
            val records = status.issues.filter { it.reference.isNotEmpty() }
            assertEquals(
                listOf(
                    Triple("category", "#2", "missing"),
                    Triple("order", "A2", "different"),
                    Triple("category", "#2", "unexpected"),
                ),
                records.map { Triple(it.entity, it.reference, it.detail) },
            )
            assertEquals(listOf("", "category", "order"), (status.issues - records.toSet()).map { it.entity })
            assertTrue(status.issues.first().detail.startsWith("source=${source.checksum} shared="))
            assertNoPersonalContent(status.issues, imported)
        }
    }

    // spectra-scenario: legacy-store-import / The failure count survives clearing the ledger
    @Test
    fun finish_失敗之後成功_保留問題並把失敗次數歸零() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val wrongSource = source.copy(checksum = "0".repeat(64))
            repeat(2) { assertEquals(ImportOutcome.CHECKSUM_MISMATCH, import(content, wrongSource)) }
            val failed = status()

            // When
            val outcome = import(content, source)

            // Then
            assertEquals(2, failed.importConsecutiveFailures)
            assertEquals(1, failed.issues.size, "同一個問題重複記錄")
            assertEquals(ImportOutcome.COMPLETED, outcome)
            assertEquals(0, status().importConsecutiveFailures)
            assertEquals(failed.issues, status().issues)
        }
    }

    // spectra-scenario: legacy-store-import / The app is terminated during the import
    @Test
    fun begin_上次匯入中斷_重做並沿用已放好的照片() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val interrupted = makeSession()
            assertNull(interrupted.begin())
            assertNull(append(interrupted, content))
            val paths = storedPhotoNames().map { "${location.photosDirectory}/$it" }
            val times = paths.associateWith { ageFile(it, days = 8) }
            handle.close()

            // When
            val session = makeSession()
            assertNull(session.begin())
            val restarted = status()
            assertNull(append(session, content))
            val outcome = session.finish(source, appVersion = "2.7.0 (1)")

            // Then
            assertEquals(0, restarted.importConsecutiveFailures)
            assertNull(restarted.importLastOutcome)
            assertEquals(ImportOutcome.COMPLETED, outcome)
            assertEquals(times, paths.associateWith { modificationTime(it) }, "已放好的照片被重寫")
        }
    }

    // spectra-scenario: legacy-store-import / The app is terminated during the import
    @Test
    fun finish_還沒呼叫就中止_原有的帳本與完成標記都還在() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            val imported = status()

            for (reason in ImportAbortReason.entries) {
                // When
                val session = makeSession()
                assertNull(session.begin())
                assertNull(append(session, content))
                val outcome = session.abort(reason)

                // Then
                assertEquals(reason.outcome, outcome)
                val status = status()
                assertEquals(content.counts, status.recordCounts)
                assertEquals(imported.importCompletedAtEpochMillis, status.importCompletedAtEpochMillis)
            }
        }
    }

    @Test
    fun finish_途中成為主要來源_拒絕清空而且原有的帳本還在() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            val session = makeSession()
            assertNull(session.begin())
            assertNull(append(session, content))
            state.update(mapOf(MigrationMetaKey.PRIMARY_SWITCHED_AT to "2000")).valueOrFail()

            // When
            val outcome = session.finish(source, appVersion = "")

            // Then
            assertEquals(ImportOutcome.CLEAR_REFUSED, outcome)
            assertEquals(content.counts, status().recordCounts)
        }
    }

    @Test
    fun appendPhoto_已放好的照片毀損_以新的檔案取代() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val interrupted = makeSession()
            assertNull(interrupted.begin())
            assertNull(append(interrupted, content))
            val damagedPath = storedPhotoNames().map { "${location.photosDirectory}/$it" }.single {
                readFile(it) == "photo one"
            }
            writeFile(damagedPath, "photo 0ne")

            // When
            val outcome = import(content, source)

            // Then
            assertEquals(ImportOutcome.COMPLETED, outcome)
            assertEquals("photo one", readFile(damagedPath))
        }
    }

    @Test
    fun finish_照片放好之後毀損_列出訂單而且不算完成() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val session = makeSession()
            assertNull(session.begin())
            assertNull(append(session, content))
            val path = storedPhotoNames().map { "${location.photosDirectory}/$it" }.single { readFile(it) == "photo two" }
            writeFile(path, "photo 2wo")

            // When
            val outcome = session.finish(source, appVersion = "2.7.0 (1)")

            // Then
            assertEquals(ImportOutcome.CHECKSUM_MISMATCH, outcome)
            val sha256 = path.substringAfterLast("/")
            assertEquals(
                listOf("A1" to "corruptedPhoto $sha256"),
                status().issues.filter { it.reference.isNotEmpty() }.map { it.reference to it.detail },
            )
        }
    }

    // spectra-scenario: legacy-store-import / Clearing is refused after a recorded switch
    // spectra-scenario: legacy-store-import / Rebuilding after a landing
    @Test
    fun begin_共用資料庫是主要來源_拒絕清空() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            val markers = listOf(
                "2000" to null,
                "2000" to "1999",
                "2000" to "2000",
                "2000" to "unknown",
                "unknown" to "3000",
            )

            for ((switchedAt, landedAt) in markers) {
                state.update(
                    mapOf(MigrationMetaKey.PRIMARY_SWITCHED_AT to switchedAt, MigrationMetaKey.LANDED_AT to landedAt),
                ).valueOrFail()

                // When
                val session = makeSession()
                val outcome = session.begin()

                // Then
                assertEquals(ImportOutcome.CLEAR_REFUSED, outcome, "$switchedAt $landedAt")
                assertEquals(ImportOutcome.CLEAR_REFUSED, session.finish(source, appVersion = ""))
                val values = state.values().valueOrFail()
                assertNull(values[MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES])
                assertEquals("completed", values[MigrationMetaKey.IMPORT_LAST_OUTCOME])
                assertEquals(2, OrderRepository(handle).fetchOrders().valueOrFail().size)
            }

            // When
            state.update(
                mapOf(MigrationMetaKey.PRIMARY_SWITCHED_AT to "2000", MigrationMetaKey.LANDED_AT to "2001"),
            ).valueOrFail()

            // Then
            assertEquals(ImportOutcome.COMPLETED, import(TestImport(), source))
            assertEquals(content.counts, status().recordCounts)
        }
    }

    @Test
    fun finish_編號或名稱重複_指出是哪一筆而且不寫入() = runTest {
        val content = TestImport(photos = emptyMap())
        val campaign = content.campaigns.single()
        val cases = listOf(
            content.copy(orders = content.orders + content.orders.last()) to ("order" to "A2"),
            content.copy(campaigns = listOf(campaign, campaign)) to ("campaign" to "C1"),
            content.copy(categories = listOf("Category A", "Category B", "Category B")) to ("category" to "#3"),
            content.copy(feeItems = content.feeItems + content.feeItems) to ("feeItem" to "#2"),
        )
        val source = content.source()
        for ((imported, expected) in cases) {
            withTestLedger {
                // When
                val outcome = import(imported, source)

                // Then
                assertEquals(ImportOutcome.CONSTRAINT_VIOLATION, outcome)
                val status = status()
                assertEquals(emptyCounts, status.recordCounts)
                assertEquals(1, status.importConsecutiveFailures)
                val issue = status.issues.single()
                assertEquals("constraintViolation", issue.code)
                assertEquals(expected, issue.entity to issue.reference)
                assertNoPersonalContent(status.issues, imported)
            }
        }
    }

    @Test
    fun append_有讀不懂的值_指出欄位並結束匯入() = runTest {
        val content = TestImport()
        val order = content.orders.first()
        val feeItem = content.feeItems.single()
        val orderSource = content.orderSources.single()
        val cases = listOf(
            content.copy(orders = listOf(order, order.copy(id = "A3", status = "lost"))) to
                Triple("order", "A3", "status"),
            content.copy(campaigns = content.campaigns.map { it.copy(status = "lost") }) to
                Triple("campaign", "C1", "status"),
            content.copy(feeItems = listOf(feeItem, feeItem.copy(name = "Fee 2", defaultValue = "1e5"))) to
                Triple("feeItem", "#2", "defaultValue"),
            content.copy(orderSources = listOf(orderSource.copy(fees = orderSource.fees.map { it.copy(value = "") }))) to
                Triple("orderSource", "#1", "fees.value"),
        )
        for ((imported, expected) in cases) {
            withTestLedger {
                // Given
                val session = makeSession()
                assertNull(session.begin())

                // When
                val outcome = append(session, imported)

                // Then
                assertEquals(ImportOutcome.INVALID_VALUE, outcome)
                assertEquals(ImportOutcome.INVALID_VALUE, session.appendOrders(emptyList()))
                assertEquals(ImportOutcome.INVALID_VALUE, session.abort(ImportAbortReason.EXPORT))
                val status = status()
                assertEquals(1, status.importConsecutiveFailures, "結束之後的呼叫又算了一次失敗")
                val issue = status.issues.single()
                assertEquals("invalidValue", issue.code)
                assertEquals(expected, Triple(issue.entity, issue.reference, issue.detail))
            }
        }
    }

    @Test
    fun finish_有一筆寫不進去_指出是哪一筆而且不寫入() = runTest {
        val content = TestImport(photos = emptyMap())
        val source = content.source()
        withTestLedger {
            // Given：SQLite 的文字不能含有 NUL
            val imported = content.copy(orders = content.orders.map { if (it.id == "A2") it.copy(notes = "a\u0000b") else it })

            // When
            val outcome = import(imported, source)

            // Then
            assertEquals(ImportOutcome.WRITE_FAILED, outcome)
            assertEquals(emptyCounts, status().recordCounts)
            assertEquals(
                listOf(Triple("writeFailed", "order", "A2")),
                status().issues.map { Triple(it.code, it.entity, it.reference) },
            )
            assertEquals("IllegalArgumentException", status().issues.single().detail)
        }
    }

    @Test
    fun finish_寫入之後讀不出來_清空帳本並算一次失敗() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val session = makeSession { PersistenceResult.Failure(PersistenceFailure.FetchFailed(Exception("/path"))) }
            assertNull(session.begin())
            assertNull(append(session, content))

            // When
            val outcome = session.finish(source, appVersion = "")

            // Then
            assertEquals(ImportOutcome.CHECKSUM_UNAVAILABLE, outcome)
            val status = status()
            assertEquals(emptyCounts, status.recordCounts)
            assertNull(status.importCompletedAtEpochMillis)
            assertEquals(1, status.importConsecutiveFailures)
            assertEquals(listOf("checksumUnavailable" to "Exception"), status.issues.map { it.code to it.detail })
        }
    }

    @Test
    fun finish_完成標記寫不進去_不算完成而且下次可以重做() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given：讀出之後資料庫就不能再寫入
            val session = makeSession {
                DatasetChecksum(handle).compute(PhotoCheck.CONTENT).also { handle.close() }
            }
            assertNull(session.begin())
            assertNull(append(session, content))

            // When
            val outcome = session.finish(source, appVersion = "")

            // Then
            assertEquals(ImportOutcome.WRITE_FAILED, outcome)
            assertEquals(OpenLedgerResult.Opened, ledger.open())
            assertNull(status().importCompletedAtEpochMillis)
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            assertEquals(content.counts, status().recordCounts)
        }
    }

    @Test
    fun finish_途中取消_不算失敗而且下次可以重做() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val isReadingBack = CompletableDeferred<Unit>()
            val session = makeSession {
                isReadingBack.complete(Unit)
                awaitCancellation()
            }
            val importing = launch {
                session.begin() ?: append(session, content) ?: session.finish(source, appVersion = "")
            }
            isReadingBack.await()

            // When
            importing.cancelAndJoin()

            // Then
            assertNull(status().importCompletedAtEpochMillis)
            assertEquals(0, status().importConsecutiveFailures)
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            assertEquals(content.counts, status().recordCounts)
        }
    }

    @Test
    fun appendPhoto_檔案順序或訂單不對_結束匯入並指出訂單() = runTest {
        val content = TestImport(photos = emptyMap())
        withTestLedger {
            for (case in listOf("missing file", "position", "unknown order")) {
                // Given
                val session = makeSession()
                assertNull(session.begin())
                assertNull(append(session, content))
                assertNull(session.appendPhoto("A1", 0, stagePhoto("first")))

                // When
                val outcome = when (case) {
                    "missing file" -> session.appendPhoto("A1", 1, "${session.photoStagingDirectory}/missing")
                    "position" -> session.appendPhoto("A2", 1, stagePhoto("second"))
                    else -> session.appendPhoto("A9", 0, stagePhoto("third"))
                }

                // Then
                assertEquals(ImportOutcome.PHOTO_FAILED, outcome, case)
            }
            assertEquals(3, status().importConsecutiveFailures)
            assertEquals(
                listOf(
                    "A1" to "photos#2 FileNotFoundException",
                    "A2" to "photos#2 outOfOrder",
                    "A9" to "photos#1 outOfOrder",
                ),
                status().issues.map { it.reference to it.detail },
            )
        }
    }

    // spectra-scenario: legacy-store-import / Duplicate order identifiers
    @Test
    fun abort_掃描發現問題_記下問題與一次失敗() = runTest {
        withTestLedger {
            // Given
            val finding = MigrationFinding("duplicateOrderID", "order", "A1", "id")
            val session = makeSession()
            assertNull(session.begin())
            assertNull(session.addFindings(listOf(finding)))

            // When
            val outcome = session.abort(ImportAbortReason.ANOMALIES)

            // Then
            assertEquals(ImportOutcome.ANOMALIES_FOUND, outcome)
            assertEquals(ImportOutcome.ANOMALIES_FOUND, status().importLastOutcome)
            assertEquals(1, status().importConsecutiveFailures)
            assertEquals(
                listOf(RecordedIssue(now.toEpochMilliseconds(), "duplicateOrderID", "order", "A1", "id")),
                status().issues,
            )
        }
    }

    @Test
    fun begin_共用資料庫打不開_不更動檔案也不算失敗() = runTest {
        withTestLedger {
            // Given
            val path = "${location.databaseDirectory}/BuyLedger-shared.db"
            writeFile(path, "not a database".repeat(100))

            // When
            val outcome = makeSession().begin()

            // Then
            assertEquals(ImportOutcome.LEDGER_UNAVAILABLE, outcome)
            assertEquals("not a database".repeat(100), readFile(path))
        }
    }

    @Test
    fun finish_同一個開團有多筆提醒_照樣匯入() = runTest {
        val links = listOf(RawReminderLink("C1", "event", 1_000), RawReminderLink("C1", "event", 2_000))
        val content = TestImport(reminderLinks = links)
        val source = content.source()
        withTestLedger {
            // When / Then
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            assertEquals(2, status().recordCounts.reminderLinks)
        }
        withTestLedger {
            // When：其中一筆的時間不同，編號相同的兩筆要一起比較
            val changed = content.copy(reminderLinks = listOf(links.first(), links.last().copy(reminderEpochMillis = 3_000)))
            assertEquals(ImportOutcome.CHECKSUM_MISMATCH, import(changed, source))

            // Then
            assertEquals(
                listOf("C1/event" to "different"),
                status().issues.filter { it.reference.isNotEmpty() }.map { it.reference to it.detail },
            )
        }
    }

    /** 客戶姓名、備註與主檔名稱都沒有出現在問題裡 */
    private fun assertNoPersonalContent(issues: List<RecordedIssue>, content: TestImport) {
        val names = content.orders.flatMap { listOf(it.customerName, it.notes) } +
            content.categories + content.campaigns.map(RawCampaign::name) + content.feeItems.map { it.name }
        assertNotEquals(emptyList(), issues)
        for (issue in issues) {
            for (name in names) assertFalse(name in "${issue.reference} ${issue.detail}", "$issue 含有 $name")
        }
    }
}
