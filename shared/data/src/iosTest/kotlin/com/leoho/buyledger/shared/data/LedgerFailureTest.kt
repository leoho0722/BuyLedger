package com.leoho.buyledger.shared.data

import kotlin.test.Test
import kotlin.test.assertEquals

/** [PersistenceFailure.toLedgerFailure] 的測試 */
class LedgerFailureTest {

    /** 驗證七種持久化失敗各自轉成對應的種類、欄位與診斷代碼 */
    @Test
    fun toLedgerFailure_七種失敗_種類欄位與代碼逐一對應() {
        // Given
        val failures = listOf(
            PersistenceFailure.DatabaseUnavailable,
            PersistenceFailure.DataCorruption("LedgerOrder", "A1", "status"),
            PersistenceFailure.UnstorableValue("OrderItem", "A2", "unitPrice"),
            PersistenceFailure.PhotoCorruption("A3", "hash"),
            PersistenceFailure.PhotoContentMismatch("hash"),
            PersistenceFailure.FetchFailed(IllegalStateException("/path/to/file")),
            PersistenceFailure.SaveFailed(IllegalArgumentException("/path/to/file")),
        )

        // When
        val converted = failures.map { it.toLedgerFailure() }

        // Then
        val expected = listOf(
            LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable"),
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "LedgerOrder", "A1", "status", "dataCorruption"),
            LedgerFailure(LedgerFailureKind.UNSTORABLE_VALUE, "OrderItem", "A2", "unitPrice", "unstorableValue"),
            LedgerFailure(LedgerFailureKind.PHOTO_CORRUPTION, "LedgerOrder", "A3", "photos", "photoCorruption"),
            LedgerFailure(LedgerFailureKind.PHOTO_CONTENT_MISMATCH, "", "", "", "photoContentMismatch"),
            LedgerFailure(LedgerFailureKind.FETCH_FAILED, "", "", "", "IllegalStateException"),
            LedgerFailure(LedgerFailureKind.SAVE_FAILED, "", "", "", "IllegalArgumentException"),
        )
        assertEquals(expected, converted)
    }

    /** 驗證只有訂單、商品項目、訂單費用與開團保留編號，其餘資料表 (含程式沒有列出的) 的編號都是空字串 */
    @Test
    fun toLedgerFailure_各種資料表_只有訂單與開團保留編號() {
        // Given
        val expectedReferences = mapOf(
            "LedgerOrder" to "key",
            "OrderItem" to "key",
            "OrderFeeEntry" to "key",
            "Campaign" to "key",
            "FeeItem" to "",
            "OrderSource" to "",
            "OrderSourceFee" to "",
            "OrderSourceAcceptedPaymentMethodFee" to "",
            "AddedLater" to "",
        )

        // When
        val references = expectedReferences.keys.associateWith { entity ->
            PersistenceFailure.DataCorruption(entity, "key", "field").toLedgerFailure().reference
        }

        // Then
        assertEquals(expectedReferences, references)
    }
}
