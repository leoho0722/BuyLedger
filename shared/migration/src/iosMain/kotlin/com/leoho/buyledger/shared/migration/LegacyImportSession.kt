@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.DatasetPosition
import com.leoho.buyledger.shared.data.InsertDatasetResult
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.RawReminderLink
import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.DatasetReport
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import com.leoho.buyledger.shared.data.diagnosticCode
import com.leoho.buyledger.shared.data.isConstraintViolation
import com.leoho.buyledger.shared.data.photo.PhotoStore
import com.leoho.buyledger.shared.data.toCampaign
import com.leoho.buyledger.shared.data.toCampaignReminderLink
import com.leoho.buyledger.shared.data.toFeeItemInfo
import com.leoho.buyledger.shared.data.toLedgerOrder
import com.leoho.buyledger.shared.data.toOrderSourceInfo
import com.leoho.buyledger.shared.data.toPaymentMethodInfo
import kotlin.time.Clock

/**
 * 把平台資料庫的帳本匯入共用資料庫；一個實例只匯入一次
 *
 * 依序呼叫 [begin]、各個 `append` 函式與 [finish]，同一時間只有一個呼叫。訂單要在它的照片之前交付，
 * 主檔要依名稱的碼點順序交付，問題才能以位置指出是哪一筆。
 *
 * 每個函式回傳 `null` 代表可以繼續；回傳結果代表匯入已經結束，之後的呼叫都回傳同一個結果。
 * 帳本到 [finish] 才清空：在那之前結束、取消或行程終止時，原有的內容都還在。
 * 取消或行程終止不算失敗，下次重做時已放好的照片會沿用
 *
 * @property handle 共用資料庫的連線
 * @property location 共用資料庫與照片的位置
 * @property reset 匯入前檢查能不能清空帳本，並清空帳本
 * @property clock 問題紀錄與匯入完成時間的來源
 * @property readBack 寫入之後讀出整份帳本並計算 checksum
 */
public class LegacyImportSession internal constructor(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
    private val reset: LedgerReset,
    private val clock: Clock,
    private val readBack: suspend () -> PersistenceResult<DatasetReport> = {
        DatasetChecksum(handle).compute(PhotoCheck.CONTENT)
    },
) {

    /** 遷移狀態與問題的讀寫 */
    private val state = MigrationStateRepository(handle)

    /** 把照片暫存檔放進照片目錄 */
    private val photoStore = PhotoStore(handle)

    /** 已交付的商品類別名稱 */
    private val categories = mutableListOf<String>()

    /** 已交付並轉換好的付款方式 */
    private val paymentMethods = mutableListOf<PaymentMethodInfo>()

    /** 已交付並轉換好的訂單來源 */
    private val orderSources = mutableListOf<OrderSourceInfo>()

    /** 已交付的對帳狀態名稱 */
    private val reconciliationStatuses = mutableListOf<String>()

    /** 已交付並轉換好的費用項目 */
    private val feeItems = mutableListOf<FeeItemInfo>()

    /** 已交付並轉換好的開團 */
    private val campaigns = mutableListOf<Campaign>()

    /** 已交付並轉換好的行事曆提醒 */
    private val reminderLinks = mutableListOf<CampaignReminderLink>()

    /** 已交付並轉換好的訂單；照片另外記在 [photos]，寫入時才併入 */
    private val orders = mutableListOf<LedgerOrder>()

    /** 每筆已交付的訂單與它放好的照片 */
    private val photos = mutableMapOf<String, MutableList<PhotoRef>>()

    /** 匯入結束時的結果 */
    private var outcome: ImportOutcome? = null

    /** 平台寫照片暫存檔的目錄，[begin] 之後就存在 */
    public val photoStagingDirectory: String get() = location.photoStagingDirectory

    /**
     * 開啟共用資料庫，還沒有時建立；帳本不可以清空時結束，不必等資料都交付
     *
     * @return 可以繼續時為 `null`；資料庫打不開也沒有建立、拒絕清空、讀不出遷移狀態或匯入已經結束時是匯入結果
     */
    public suspend fun begin(): ImportOutcome? = step {
        if (!handle.openOrCreate(location)) return@step end(ImportOutcome.LEDGER_UNAVAILABLE)
        reset.findClearObstacle()?.let { endIfNotCleared(it) }
    }

    /**
     * 記錄匯入前掃描到的問題；要中止時接著呼叫 [abort]
     *
     * @param findings 掃描到的問題
     * @return 可以繼續時為 `null`；問題寫不進去或匯入已經結束時是匯入結果
     */
    public suspend fun addFindings(findings: List<MigrationFinding>): ImportOutcome? = step {
        val failure = state.addIssues(findings.toIssues(clock)).failureOrNull() ?: return@step null
        end(ImportOutcome.WRITE_FAILED, writeFailure(step = "addFindings", failure))
    }

    /**
     * 加入主檔
     *
     * @param categories 商品類別名稱
     * @param paymentMethods 付款方式主檔
     * @param orderSources 訂單來源主檔
     * @param reconciliationStatuses 對帳狀態名稱
     * @return 可以繼續時為 `null`；訂單來源轉換失敗或匯入已經結束時是匯入結果
     */
    public suspend fun appendReferenceData(
        categories: List<String>,
        paymentMethods: List<RawPaymentMethod>,
        orderSources: List<RawOrderSource>,
        reconciliationStatuses: List<String>,
    ): ImportOutcome? = step {
        this.categories += categories
        this.paymentMethods += paymentMethods.map(RawPaymentMethod::toPaymentMethodInfo)
        this.reconciliationStatuses += reconciliationStatuses
        append(DatasetEntity.ORDER_SOURCE, orderSources, this.orderSources, { it.name }, RawOrderSource::toOrderSourceInfo)
    }

    /**
     * 加入費用項目
     *
     * @param feeItems 費用項目主檔
     * @return 可以繼續時為 `null`；有一筆轉換失敗或匯入已經結束時是匯入結果
     */
    public suspend fun appendFeeItems(feeItems: List<RawFeeItem>): ImportOutcome? = step {
        append(DatasetEntity.FEE_ITEM, feeItems, this.feeItems, { it.name }, RawFeeItem::toFeeItemInfo)
    }

    /**
     * 加入開團
     *
     * @param campaigns 要加入的開團
     * @return 可以繼續時為 `null`；有一筆轉換失敗或匯入已經結束時是匯入結果
     */
    public suspend fun appendCampaigns(campaigns: List<RawCampaign>): ImportOutcome? = step {
        append(DatasetEntity.CAMPAIGN, campaigns, this.campaigns, { it.id }, RawCampaign::toCampaign)
    }

    /**
     * 加入行事曆提醒
     *
     * @param links 開團在系統行事曆的提醒
     * @return 可以繼續時為 `null`；匯入已經結束時是匯入結果
     */
    public suspend fun appendReminderLinks(links: List<RawReminderLink>): ImportOutcome? = step {
        reminderLinks += links.map(RawReminderLink::toCampaignReminderLink)
        null
    }

    /**
     * 加入一批訂單
     *
     * @param orders 不含照片的訂單；照片之後以 [appendPhoto] 逐張交付
     * @return 可以繼續時為 `null`；有一筆轉換失敗或匯入已經結束時是匯入結果
     */
    public suspend fun appendOrders(orders: List<RawOrder>): ImportOutcome? = step {
        for (order in orders) photos[order.id] = mutableListOf()
        append(DatasetEntity.ORDER, orders, this.orders, { it.id }, RawOrder::toLedgerOrder)
    }

    /**
     * 放好一筆訂單的一張照片，成功後暫存檔會被移走
     *
     * @param orderId 照片所屬的訂單編號，要先以 [appendOrders] 交付
     * @param position 照片在訂單裡的位置，從 0 開始依序交付
     * @param stagingPath 直接放在 [photoStagingDirectory] 的檔案
     * @return 可以繼續時為 `null`；訂單沒有交付、順序不對、照片放不進照片目錄或匯入已經結束時是匯入結果
     */
    public suspend fun appendPhoto(orderId: String, position: Int, stagingPath: String): ImportOutcome? = step {
        val orderPhotos = photos[orderId]?.takeIf { it.size == position }
        // 既有的檔案要重算雜湊：可能是上次中斷時留下的，不能只看大小
        val adopted = orderPhotos?.let { photoStore.adopt(stagingPath, verifiesExisting = true) }
        val photo = adopted?.valueOrNull()
        if (photo == null) {
            val finding = MigrationFinding(
                code = SharedFindingCode.PHOTO_FAILED.code,
                entity = DatasetEntity.ORDER.storedValue,
                reference = orderId,
                detail = "photos#${position + 1} ${adopted?.failureOrNull()?.diagnosticCode ?: "outOfOrder"}",
            )
            return@step end(ImportOutcome.PHOTO_FAILED, listOf(finding))
        }
        orderPhotos += photo
        null
    }

    /**
     * 由平台中止，並算作一次失敗
     *
     * @param reason 中止的原因
     * @return 中止的匯入結果；匯入已經結束時是原本的結果，不再算一次失敗
     */
    public suspend fun abort(reason: ImportAbortReason): ImportOutcome = outcome ?: end(reason.outcome)

    /**
     * 清空帳本後寫入全部的資料，和 [source] 比對後記下匯入完成
     *
     * 比對會重新讀取每一張照片；不同時清空帳本，並記下不同的地方
     *
     * @param source 平台對實際交付的內容計算的 checksum
     * @param appVersion 執行匯入的 App 版本，完成時記在遷移狀態
     * @return 匯入的結果；匯入已經結束時是原本的結果
     */
    public suspend fun finish(source: ImportSource, appVersion: String): ImportOutcome {
        outcome?.let { return it }
        // 原有的帳本可能是唯一完整的一份，全部交付之後才清空
        endIfNotCleared(reset.clearLedger())?.let { return it }
        val inserted = LedgerDatasetRepository(handle).insertAll(makeDataset())
        if (inserted is InsertDatasetResult.Failed) return end(inserted)
        val report = when (val result = readBack()) {
            is PersistenceResult.Success -> result.value
            is PersistenceResult.Failure -> {
                val detail = result.failure.diagnosticCode
                val code = SharedFindingCode.CHECKSUM_UNAVAILABLE.code
                val finding = MigrationFinding(code, entity = "", reference = "", detail)
                return discardLedger(ImportOutcome.CHECKSUM_UNAVAILABLE, listOf(finding))
            }
        }
        if (report.checksum != source.checksum) {
            return discardLedger(ImportOutcome.CHECKSUM_MISMATCH, source.differences(report))
        }
        val markers = mapOf(
            MigrationMetaKey.IMPORT_COMPLETED_AT to clock.now().toEpochMilliseconds().toString(),
            MigrationMetaKey.IMPORT_SOURCE_CHECKSUM to source.checksum,
            MigrationMetaKey.IMPORT_APP_VERSION to appVersion,
            MigrationMetaKey.IMPORT_ENTITY_COUNTS to report.entityCountsJson(),
            MigrationMetaKey.IMPORT_LAST_OUTCOME to ImportOutcome.COMPLETED.code,
            MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to null,
        )
        state.update(markers).failureOrNull()?.let {
            return discardLedger(ImportOutcome.WRITE_FAILED, writeFailure(step = "completionMarker", it))
        }
        return end(ImportOutcome.COMPLETED)
    }

    /**
     * 把已交付的內容組成要寫入的整份帳本
     *
     * @return 整份帳本，訂單帶有放好的照片
     */
    private fun makeDataset() = LedgerDataset(
        categories = categories,
        paymentMethods = paymentMethods,
        orderSources = orderSources,
        reconciliationStatuses = reconciliationStatuses,
        feeItems = feeItems,
        campaigns = campaigns,
        reminderLinks = reminderLinks,
        orders = orders.map { it.copy(photos = photos.getValue(it.id)) },
    )

    /**
     * 清空帳本的 [result] 不是成功時結束匯入
     *
     * @param result 檢查或清空帳本的結果
     * @return [result] 是 [ClearLedgerResult.CLEARED] 時為 `null`，否則是匯入結果
     */
    private suspend fun endIfNotCleared(result: ClearLedgerResult): ImportOutcome? = when (result) {
        ClearLedgerResult.CLEARED -> null
        ClearLedgerResult.REFUSED -> end(ImportOutcome.CLEAR_REFUSED)
        ClearLedgerResult.FAILED -> end(ImportOutcome.WRITE_FAILED, writeFailure(step = "clearLedger"))
    }

    /**
     * 執行一個步驟；匯入已經結束時不執行
     *
     * @param block 要執行的步驟
     * @return [block] 的回傳值；匯入已經結束時是原本的結果
     */
    private inline fun step(block: () -> ImportOutcome?): ImportOutcome? = outcome ?: block()

    /**
     * 轉換 [records] 並加進 [target]，遇到讀不懂的值就結束匯入
     *
     * @param Raw 平台交來的型別
     * @param Record 轉換後的領域型別
     * @param entity 紀錄的種類
     * @param records 平台交來的一批紀錄
     * @param target 收集轉換結果的清單
     * @param key 取出一筆紀錄的編號或名稱
     * @param convert 把一筆紀錄轉成領域型別
     * @return 全部轉換成功時為 `null`，否則是匯入結果
     */
    private suspend fun <Raw, Record> append(
        entity: DatasetEntity,
        records: List<Raw>,
        target: MutableList<Record>,
        key: (Raw) -> String,
        convert: (Raw) -> PersistenceResult<Record>,
    ): ImportOutcome? {
        for (record in records) {
            when (val result = convert(record)) {
                is PersistenceResult.Success -> target += result.value
                is PersistenceResult.Failure -> {
                    val reference = reference(entity, key(record), target.size)
                    return end(result.failure, entity, reference)
                }
            }
        }
        return null
    }

    /**
     * 整份帳本寫入失敗時結束匯入，知道是哪一筆時一併記下
     *
     * @param inserted 寫入失敗的結果
     * @return 匯入的結果
     */
    private suspend fun end(inserted: InsertDatasetResult.Failed): ImportOutcome {
        val position = inserted.position
            ?: return end(ImportOutcome.WRITE_FAILED, writeFailure(step = "insertAll", inserted.failure))
        return end(inserted.failure, position.entity, reference(position.entity, key(position), position.index))
    }

    /**
     * 取出 [position] 那一筆的編號；主檔的名稱不會寫進問題，所以不必取出
     *
     * @param position 紀錄的種類，以及在已交付內容裡的索引
     * @return 開團與訂單是編號，提醒是 `<開團編號>/<事件識別碼>`，主檔是空字串
     */
    private fun key(position: DatasetPosition): String = when (position.entity) {
        DatasetEntity.CAMPAIGN -> campaigns[position.index].id
        DatasetEntity.CAMPAIGN_REMINDER_LINK -> reminderLinks[position.index].run { "$campaignId/$eventIdentifier" }
        DatasetEntity.ORDER -> orders[position.index].id
        else -> ""
    }

    /**
     * 因為 [failure] 結束匯入，並記下是哪一筆
     *
     * @param failure 失敗的原因，決定匯入結果與問題代碼
     * @param entity 紀錄的種類
     * @param reference 問題裡指出這一筆的寫法
     * @return 匯入的結果
     */
    private suspend fun end(failure: PersistenceFailure, entity: DatasetEntity, reference: String): ImportOutcome {
        fun finding(code: SharedFindingCode, detail: String) =
            listOf(MigrationFinding(code.code, entity.storedValue, reference, detail))
        return when {
            failure is PersistenceFailure.DataCorruption ->
                end(ImportOutcome.INVALID_VALUE, finding(SharedFindingCode.INVALID_VALUE, failure.field))
            failure is PersistenceFailure.UnstorableValue ->
                end(ImportOutcome.INVALID_VALUE, finding(SharedFindingCode.INVALID_VALUE, failure.field))
            failure is PersistenceFailure.SaveFailed && failure.isConstraintViolation ->
                end(ImportOutcome.CONSTRAINT_VIOLATION, finding(SharedFindingCode.CONSTRAINT_VIOLATION, detail = ""))
            else -> end(ImportOutcome.WRITE_FAILED, finding(SharedFindingCode.WRITE_FAILED, failure.diagnosticCode))
        }
    }

    /**
     * 組出和特定紀錄無關的寫入失敗
     *
     * @param step 失敗的步驟
     * @param failure 失敗的原因；`null` 時問題只寫步驟
     * @return 只有一個問題的清單
     */
    private fun writeFailure(step: String, failure: PersistenceFailure? = null): List<MigrationFinding> {
        val detail = listOfNotNull(step, failure?.diagnosticCode).joinToString(" ")
        return listOf(MigrationFinding(SharedFindingCode.WRITE_FAILED.code, entity = "", reference = "", detail))
    }

    /**
     * 清掉已經寫入但不能使用的帳本；清不掉時留給下次匯入，沒有完成標記的帳本不會被使用
     *
     * @param outcome 匯入的結果
     * @param findings 要記下的問題
     * @return 傳入的 [outcome]
     */
    private suspend fun discardLedger(
        outcome: ImportOutcome,
        findings: List<MigrationFinding> = emptyList(),
    ): ImportOutcome {
        reset.clearLedger()
        return end(outcome, findings)
    }

    /**
     * 結束匯入，失敗時記下問題與連續失敗的次數；記不下來時仍回傳原本的結果
     *
     * @param outcome 匯入的結果
     * @param findings 要記下的問題；不算失敗的結果不記錄
     * @return 傳入的 [outcome]
     */
    private suspend fun end(outcome: ImportOutcome, findings: List<MigrationFinding> = emptyList()): ImportOutcome {
        this.outcome = outcome
        if (outcome.isCountedAsFailure) {
            state.addIssues(findings.toIssues(clock))
            val failureCount = state.value(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES).valueOrNull()?.toIntOrNull() ?: 0
            state.update(
                mapOf(
                    MigrationMetaKey.IMPORT_LAST_OUTCOME to outcome.code,
                    MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to (failureCount + 1).toString(),
                ),
            )
        }
        return outcome
    }
}

/**
 * 建立 [LegacyImportSession]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫的連線
 * @param location 共用資料庫與照片的位置
 * @param reset 匯入前檢查能不能清空帳本，並清空帳本
 * @param clock 問題紀錄與匯入完成時間的來源
 * @return 還沒開始的匯入
 */
public fun makeLegacyImportSession(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
    reset: LedgerReset,
    clock: Clock,
): LegacyImportSession = LegacyImportSession(handle, location, reset, clock)

/**
 * 每一種紀錄的筆數，寫成 JSON；鍵只有固定的英文名稱，不需要跳脫
 *
 * @return 以紀錄種類名稱為鍵、筆數為值的 JSON 物件
 */
private fun DatasetReport.entityCountsJson(): String =
    entities.joinToString(",", prefix = "{", postfix = "}") { "\"${it.entity.storedValue}\":${it.recordCount}" }
