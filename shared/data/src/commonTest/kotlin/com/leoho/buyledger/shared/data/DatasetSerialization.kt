package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.StoredValueEnum
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.time.Instant

/**
 * 資料集的一行，也就是一筆紀錄
 *
 * @property entity 紀錄種類
 * @property key 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
 * @property fields 依固定順序的欄位
 */
internal class DatasetLine(
    val entity: DatasetEntity,
    val key: String,
    val fields: DatasetFields,
) {

    /** 沒有多餘空白的 JSON，不含換行 */
    val text: String
        get() = buildString { appendJson(fields) }
}

/**
 * 一筆紀錄或其中一個內嵌值的欄位，依序寫出
 *
 * 欄位的名稱、順序與值的寫法固定，`repository-scenarios` 的期望值以它記錄
 *
 * @property fields 欄位名稱與值，依寫出的順序
 */
internal class DatasetFields(vararg val fields: Pair<String, Any?>)

/**
 * 讀取資料庫的全部紀錄
 *
 * @return 帳本的全部紀錄，訂單帶有照片的雜湊與大小
 * @throws PersistenceFailureException 有讀不懂的欄位時
 */
internal fun LedgerDatabase.readDataset(): LedgerDataset {
    val lookups = LookupRecords(this)
    val campaigns = CampaignRecords(this)
    val orders = OrderRecords(this)
    return LedgerDataset(
        categories = lookups.fetchCategories(),
        paymentMethods = lookups.fetchPaymentMethods(),
        orderSources = lookups.fetchOrderSources(),
        reconciliationStatuses = lookups.fetchReconciliationStatuses(),
        feeItems = lookups.fetchFeeItems(),
        campaigns = campaigns.fetchAll(),
        reminderLinks = campaigns.fetchReminderLinks(),
        orders = orders.fetchAll().map { it.copy(photos = orders.fetchPhotos(it.id)) },
    )
}

/**
 * 把帳本的每一筆紀錄寫成資料集的一行
 *
 * @return 資料集的每一行，依 [DatasetEntity] 的順序分組，順序只由內容決定
 */
internal fun LedgerDataset.lines(): List<DatasetLine> = buildList {
    categories.sortedWith(codePointOrder).forEach { name ->
        add(DatasetLine(DatasetEntity.CATEGORY, name, DatasetFields("name" to name)))
    }
    paymentMethods.sortedWith(compareBy(codePointOrder) { it.name }).forEach {
        add(DatasetLine(DatasetEntity.PAYMENT_METHOD, it.name, it.datasetFields()))
    }
    orderSources.sortedWith(compareBy(codePointOrder) { it.name }).forEach {
        add(DatasetLine(DatasetEntity.ORDER_SOURCE, it.name, it.datasetFields()))
    }
    reconciliationStatuses.sortedWith(codePointOrder).forEach { name ->
        add(DatasetLine(DatasetEntity.RECONCILIATION_STATUS, name, DatasetFields("name" to name)))
    }
    feeItems.sortedWith(compareBy(codePointOrder) { it.name }).forEach {
        add(DatasetLine(DatasetEntity.FEE_ITEM, it.name, it.datasetFields()))
    }
    campaigns.sortedWith(compareBy(codePointOrder) { it.id }).forEach {
        add(DatasetLine(DatasetEntity.CAMPAIGN, it.id, it.datasetFields()))
    }
    reminderLinks.sortedWith(reminderLinkOrder).forEach {
        val key = "${it.campaignId}/${it.eventIdentifier}"
        add(DatasetLine(DatasetEntity.CAMPAIGN_REMINDER_LINK, key, it.datasetFields()))
    }
    orders.sortedWith(compareBy(codePointOrder) { it.id }).forEach {
        add(DatasetLine(DatasetEntity.ORDER, it.id, it.datasetFields()))
    }
}

/** 依 code point 比較字串的順序 */
private val codePointOrder = Comparator(::compareCodePoints)

/** 同一個開團可以有識別碼相同的提醒，最後以時間決定先後 */
private val reminderLinkOrder = compareBy<CampaignReminderLink, String>(codePointOrder) { it.campaignId }
    .thenBy(codePointOrder) { it.eventIdentifier }
    .thenBy { it.reminderTimestamp }

/**
 * 付款方式寫進資料集的欄位
 *
 * @return 名稱與兩個分類
 */
private fun PaymentMethodInfo.datasetFields() = DatasetFields(
    "name" to name,
    "isCardless" to flags.isCardless,
    "isBankTransfer" to flags.isBankTransfer,
)

/**
 * 訂單來源寫進資料集的欄位
 *
 * @return 名稱、費用與接受的付款方式，清單維持原本的順序
 */
private fun OrderSourceInfo.datasetFields() = DatasetFields(
    "name" to name,
    "fees" to fees.map { it.datasetFields() },
    "acceptedPaymentMethods" to acceptedPaymentMethods.map { method ->
        DatasetFields(
            "paymentMethodName" to method.paymentMethodName,
            "fees" to method.fees.map { it.datasetFields() },
        )
    },
)

/**
 * 費用數值寫進資料集的欄位
 *
 * @return 費用項目名稱與數值
 */
private fun FeeItemValue.datasetFields() = DatasetFields("feeItemName" to feeItemName, "value" to value)

/**
 * 費用項目寫進資料集的欄位
 *
 * @return 費用項目的全部欄位
 */
private fun FeeItemInfo.datasetFields() = DatasetFields(
    "name" to name,
    "calculation" to calculation,
    "rateBase" to rateBase,
    "rounding" to rounding,
    "defaultValue" to defaultValue,
    "appliesToNewOrders" to appliesToNewOrders,
)

/**
 * 開團寫進資料集的欄位
 *
 * @return 開團的全部欄位
 */
private fun Campaign.datasetFields() = DatasetFields(
    "id" to id,
    "name" to name,
    "openDate" to openDate,
    "closeDate" to closeDate,
    "status" to status,
    "settledDate" to settledDate,
    "notes" to notes,
)

/**
 * 行事曆提醒寫進資料集的欄位
 *
 * @return 提醒的全部欄位
 */
private fun CampaignReminderLink.datasetFields() = DatasetFields(
    "campaignId" to campaignId,
    "eventIdentifier" to eventIdentifier,
    "reminderTimestamp" to reminderTimestamp,
)

/**
 * 訂單寫進資料集的欄位
 *
 * @return 訂單的全部欄位；照片只寫雜湊
 */
private fun LedgerOrder.datasetFields() = DatasetFields(
    "id" to id,
    "customerName" to customer.name,
    "customerInitials" to customer.initials,
    "customerTier" to customer.tier,
    "status" to status,
    "currency" to currency.storedValue,
    "date" to date,
    "items" to items.map { it.datasetFields() },
    "itemCost" to itemCost,
    "domesticShipping" to domesticShipping,
    "internationalShipping" to internationalShipping,
    "foreignDomesticShipping" to foreignDomesticShipping,
    "chargedAmount" to chargedAmount,
    "cardlessDeductionAmount" to cardlessDeductionAmount,
    "cardlessSupplementAmount" to cardlessSupplementAmount,
    "orderSource" to orderSource,
    "categories" to categories,
    "paymentMethod" to paymentMethod,
    "notes" to notes,
    "reconciliationStatus" to reconciliationStatus,
    "campaignNames" to campaignNames,
    "paymentReceiptStatus" to paymentReceiptStatus,
    "photos" to photos.map { it.sha256 },
    "mergedSourceIds" to mergedSourceIds,
    "feeEntries" to feeEntries.map { it.datasetFields() },
)

/**
 * 商品項目寫進資料集的欄位
 *
 * 不含識別碼：錄製案例時的來源沒有保存它
 *
 * @return 名稱、數量與單價
 */
private fun LedgerOrderItem.datasetFields() = DatasetFields(
    "name" to name,
    "quantity" to quantity,
    "unitPrice" to unitPrice,
)

/**
 * 訂單費用寫進資料集的欄位
 *
 * @return 費用的全部欄位
 */
private fun OrderFeeEntry.datasetFields() = DatasetFields(
    "name" to name,
    "calculation" to calculation,
    "rateBase" to rateBase,
    "rounding" to rounding,
    "value" to value,
    "origin" to origin,
)

/**
 * 把 [value] 以 JSON 接在後面
 *
 * 金額寫成正規化十進位字串，時間寫成整數毫秒，列舉寫成保存值；沒有值時寫 `null`
 *
 * @param value 要寫出的值；清單與 [DatasetFields] 會逐一寫出內容
 * @throws IllegalStateException [value] 或其中的值是沒有寫法的型別時
 */
private fun StringBuilder.appendJson(value: Any?) {
    when (value) {
        null, is Boolean, is Int -> append(value)

        is String -> appendJsonString(value)

        is BigDecimal -> appendJsonString(CanonicalDecimal.format(value))

        is Instant -> append(value.toEpochMilliseconds())

        is StoredValueEnum -> appendJsonString(value.storedValue)

        is List<*> -> appendJoined(value, "[", "]") { appendJson(it) }

        is DatasetFields -> appendJoined(value.fields.asList(), "{", "}") { (name, fieldValue) ->
            appendJsonString(name)
            append(':')
            appendJson(fieldValue)
        }

        else -> error("資料集沒有 ${value::class.simpleName} 的寫法")
    }
}

/**
 * 把 [values] 以逗號分隔接在後面，前後加上 [prefix] 與 [postfix]
 *
 * @param T 元素的型別
 * @param values 要寫出的元素
 * @param prefix 開頭的符號
 * @param postfix 結尾的符號
 * @param append 寫出一個元素
 */
private fun <T> StringBuilder.appendJoined(
    values: List<T>,
    prefix: String,
    postfix: String,
    append: (T) -> Unit,
) {
    append(prefix)
    values.forEachIndexed { index, value ->
        if (index > 0) append(',')
        append(value)
    }
    append(postfix)
}

/**
 * 把 [text] 寫成 JSON 字串接在後面
 *
 * 只跳脫引號、反斜線與 U+0000 到 U+001F，其餘照原樣；函式庫的預設寫法和案例檔不同
 *
 * @param text 要寫出的內容
 */
private fun StringBuilder.appendJsonString(text: String) {
    append('"')
    for (character in text) {
        when {
            character == '"' || character == '\\' -> append('\\').append(character)
            character < ' ' -> append("\\u").append(character.code.toString(radix = 16).padStart(4, '0'))
            else -> append(character)
        }
    }
    append('"')
}
