@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.InsertDatasetResult
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.RawAcceptedPaymentMethod
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawFeeValue
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.RawOrderFeeEntry
import com.leoho.buyledger.shared.data.RawOrderItem
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.RawReminderLink
import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import com.leoho.buyledger.shared.data.photo.PhotoStore
import com.leoho.buyledger.shared.data.toCampaign
import com.leoho.buyledger.shared.data.toCampaignReminderLink
import com.leoho.buyledger.shared.data.toFeeItemInfo
import com.leoho.buyledger.shared.data.toLedgerOrder
import com.leoho.buyledger.shared.data.toOrderSourceInfo
import com.leoho.buyledger.shared.data.toPaymentMethodInfo
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * 一份要匯入的帳本，每一種紀錄都有內容
 *
 * @property photos 各訂單的照片內容，依序
 */
internal data class TestImport(
    val categories: List<String> = listOf("Category A", "Category B"),
    val paymentMethods: List<RawPaymentMethod> =
        listOf(RawPaymentMethod("Cash", isCardless = false, isBankTransfer = false)),
    val orderSources: List<RawOrderSource> = listOf(
        RawOrderSource(
            name = "Shop",
            fees = listOf(RawFeeValue("Fee", "0.015")),
            acceptedPaymentMethods = listOf(RawAcceptedPaymentMethod("Cash", listOf(RawFeeValue("Fee", "5")))),
        ),
    ),
    val reconciliationStatuses: List<String> = listOf("Done"),
    val feeItems: List<RawFeeItem> = listOf(
        RawFeeItem("Fee", "rate", "chargedAmount", "roundHalfUp", defaultValue = "0.05", appliesToNewOrders = true),
    ),
    val campaigns: List<RawCampaign> =
        listOf(RawCampaign("C1", "Spring", 1_700_000_000_000, null, "ongoing", null, notes = "")),
    val reminderLinks: List<RawReminderLink> = listOf(RawReminderLink("C1", "event-1", 1_700_000_000_000)),
    val orders: List<RawOrder> = listOf(makeRawOrder("A1"), makeRawOrder("A2")),
    val photos: Map<String, List<String>> = mapOf("A1" to listOf("photo one", "photo two"), "A2" to listOf("photo one")),
) {

    val counts = LedgerRecordCounts(
        categories = categories.size,
        paymentMethods = paymentMethods.size,
        orderSources = orderSources.size,
        reconciliationStatuses = reconciliationStatuses.size,
        feeItems = feeItems.size,
        campaigns = campaigns.size,
        reminderLinks = reminderLinks.size,
        orders = orders.size,
    )

    /** 平台會算出的 checksum；寫進另一個暫存資料庫再讀出來計算，不經過要測試的匯入 */
    suspend fun source(): ImportSource {
        lateinit var source: ImportSource
        withTestLedger {
            assertNull(makeSession().begin())
            val photoRefs = photos.mapValues { (_, contents) ->
                contents.map { PhotoStore(handle).adopt(stagePhoto(it), verifiesExisting = false).valueOrFail() }
            }
            assertEquals(
                InsertDatasetResult.Inserted,
                LedgerDatasetRepository(handle).insertAll(dataset(photoRefs)),
            )
            val report = DatasetChecksum(handle).compute(PhotoCheck.CONTENT).valueOrFail()
            source = ImportSource(
                checksum = assertNotNull(report.checksum),
                entities = report.entities.map {
                    ImportSourceEntity(it.entity.rawValue, it.recordCount, assertNotNull(it.checksum))
                },
                records = report.records.map { ImportSourceRecord(it.entity.rawValue, it.key, it.sha256) },
            )
        }
        return source
    }

    private fun dataset(photoRefs: Map<String, List<PhotoRef>>) = LedgerDataset(
        categories = categories,
        paymentMethods = paymentMethods.map { it.toPaymentMethodInfo() },
        orderSources = orderSources.map { it.toOrderSourceInfo().valueOrFail() },
        reconciliationStatuses = reconciliationStatuses,
        feeItems = feeItems.map { it.toFeeItemInfo().valueOrFail() },
        campaigns = campaigns.map { it.toCampaign().valueOrFail() },
        reminderLinks = reminderLinks.map { it.toCampaignReminderLink() },
        orders = orders.map { it.toLedgerOrder().valueOrFail().copy(photos = photoRefs[it.id].orEmpty()) },
    )
}

/** 交付 [content] 的全部資料，直到匯入結束或全部交完；要先呼叫 `begin` */
internal suspend fun MigrationTestLedger.append(session: LegacyImportSession, content: TestImport): ImportOutcome? {
    val steps = listOf(
        suspend {
            session.appendReferenceData(
                content.categories,
                content.paymentMethods,
                content.orderSources,
                content.reconciliationStatuses,
            )
        },
        suspend { session.appendCampaigns(content.campaigns) },
        suspend { session.appendReminderLinks(content.reminderLinks) },
        suspend { session.appendFeeItems(content.feeItems) },
        suspend { session.appendOrders(content.orders) },
    )
    for (step in steps) step()?.let { return it }
    for ((orderId, photos) in content.photos) {
        photos.forEachIndexed { index, photo ->
            session.appendPhoto(orderId, index, stagePhoto(photo))?.let { return it }
        }
    }
    return null
}

/** 完整匯入 [content] */
internal suspend fun MigrationTestLedger.import(content: TestImport, source: ImportSource): ImportOutcome {
    val session = makeSession()
    return session.begin() ?: append(session, content) ?: session.finish(source, appVersion = "2.7.0 (1)")
}

/** 客戶姓名與備註都有內容的訂單 */
internal fun makeRawOrder(id: String) = RawOrder(
    id = id,
    customerName = "Customer",
    customerInitials = "C",
    customerTier = "new",
    status = "confirmed",
    currency = "JPY",
    dateEpochMillis = 1_700_000_000_123,
    items = listOf(RawOrderItem("item-$id", "Item", quantity = 2, unitPrice = "12.5")),
    itemCost = "25",
    domesticShipping = "0",
    internationalShipping = "0",
    foreignDomesticShipping = "0",
    chargedAmount = "30",
    cardlessDeductionAmount = "0",
    cardlessSupplementAmount = "0",
    orderSource = "Shop",
    categories = listOf("Category B", "Category A"),
    paymentMethod = "Cash",
    notes = "Secret note",
    reconciliationStatus = "Done",
    campaignNames = listOf("Spring"),
    paymentReceiptStatus = "pending",
    mergedSourceIds = listOf("M1"),
    feeEntries = listOf(RawOrderFeeEntry("Fee", "rate", "chargedAmount", "roundHalfUp", "0.015", "orderSource")),
)
