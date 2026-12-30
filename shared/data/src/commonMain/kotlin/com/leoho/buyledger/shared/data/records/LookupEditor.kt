package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawFeeValue
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.data.toRawFeeItem
import com.leoho.buyledger.shared.data.toRawOrderSource
import com.leoho.buyledger.shared.data.toRawPaymentMethod
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.domain.OrderSourceRejection
import com.leoho.buyledger.shared.domain.applyingPaymentMethodFlags
import com.leoho.buyledger.shared.domain.mergeBlockers
import com.leoho.buyledger.shared.domain.merging
import com.leoho.buyledger.shared.domain.orderSourcesBlockingCalculationChange
import com.leoho.buyledger.shared.domain.removingFeeItem
import com.leoho.buyledger.shared.domain.removingPaymentMethod
import com.leoho.buyledger.shared.domain.renamingFeeItem
import com.leoho.buyledger.shared.domain.renamingPaymentMethod
import com.leoho.buyledger.shared.domain.violation

/**
 * 主檔的寫入，以及訂單與訂單來源的連帶更新；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一個交易內使用
 *
 * 名稱以 [nameKey] 比對，不看 Unicode 寫法；主檔已有同一個名稱時保留它的寫法，改寫的引用也用這個寫法。
 * 被業務規則拒絕時回傳原因，回傳前沒有寫入任何資料
 *
 * @param database 已開啟的資料庫
 * @property collator 名稱在畫面上的排序規則
 */
internal class LookupEditor(database: LedgerDatabase, private val collator: NameCollator) {

    /** 主檔在資料庫的讀寫 */
    private val lookups = LookupRecords(database)

    /** 訂單在資料庫的讀寫，用來改寫引用主檔名稱的訂單 */
    private val orders = OrderRecords(database)

    /** 讀出排序過的主檔 */
    private val reader = LookupCatalogReader(lookups, collator)

    /**
     * 讀出目前的主檔
     *
     * @return 全部主檔，依名稱排序
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有費用項目或訂單來源的值讀不懂時
     */
    fun catalog(): LookupCatalog = reader.readAll()

    /**
     * 新增主檔項目；名稱是空白時不寫入，已有相同名稱時只有付款方式會更新分類
     *
     * @param kind 主檔種類
     * @param addition 名稱與付款方式分類；名稱會先去掉頭尾空白，分類只有付款方式使用
     */
    fun addItem(kind: LookupKind, addition: LookupItemAddition) {
        val name = addition.name.trimmedWhitespace()
        when {
            name.isEmpty() -> return
            kind == LookupKind.PAYMENT_METHOD -> savePaymentMethod(name, addition.flags)
            else -> insertIfAbsent(kind, name)
        }
    }

    /**
     * 刪除主檔項目；訂單保留原本的名稱，付款方式另外從訂單來源移除
     *
     * @param kind 主檔種類
     * @param name 要刪除的名稱
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException [kind] 是付款方式，而且有訂單來源的值讀不懂時
     */
    fun removeItem(kind: LookupKind, name: String) {
        deleteNames(kind, name)
        if (kind == LookupKind.PAYMENT_METHOD) rewriteOrderSources { it.removingPaymentMethod(name) }
    }

    /**
     * 改名並更新訂單；已有 [newName] 時併入它，[oldName] 已不存在時不寫入
     *
     * 做法是刪除舊名稱再寫入新名稱，不保留訂單來源的設定與付款方式的分類，所以只用在商品類別與對帳狀態
     *
     * @param kind 主檔種類
     * @param oldName 原本的名稱
     * @param newName 新名稱
     * @return 寫入後的主檔；[oldName] 已不存在時是衝突
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 要改寫的訂單有讀不懂的欄位，
     *     或寫入後讀主檔時有值讀不懂時
     */
    fun renameItem(
        kind: LookupKind,
        oldName: String,
        newName: String,
    ): LookupRenameOutcome {
        if (storedNames(kind, oldName).isEmpty()) return LookupRenameOutcome.Conflict

        val writtenName = storedNames(kind, newName).firstOrNull() ?: newName
        deleteNames(kind, oldName)
        insertIfAbsent(kind, writtenName)
        renameInOrders(kind, oldName, writtenName)
        return LookupRenameOutcome.Written(catalog())
    }

    /**
     * 更新付款方式的名稱與分類，並套用到使用原本名稱的訂單；已有 [newName] 時併入它
     *
     * 併入時，原本就使用 [newName] 的訂單不變
     *
     * @param base 呼叫端讀到的付款方式
     * @param newName 新名稱，已去掉頭尾空白且不是空的；和原本的名稱是同一個名稱時主檔只更新分類
     * @param flags 新的分類，併入既有的付款方式時主檔也改用它
     * @return 寫入後的主檔與原本使用舊名稱的訂單 (不含照片)；付款方式和 [base] 不同或已不存在時是衝突
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 改名時有訂單來源的值讀不懂，要改寫的訂單有讀不懂的欄位，
     *     或寫入後讀主檔時有值讀不懂時
     */
    fun editPaymentMethod(
        base: PaymentMethodInfo,
        newName: String,
        flags: PaymentMethodFlags,
    ): PaymentMethodEditResult {
        val original = lookups.fetchPaymentMethods().firstNamed(base.name) { it.name }
        if (original == null || !original.isUnchanged(since = base)) {
            return PaymentMethodEditResult.Conflict(original)
        }

        val oldName = base.name
        val writtenName = storedNames(LookupKind.PAYMENT_METHOD, newName).firstOrNull() ?: newName
        if (!isSameName(oldName, newName)) {
            deleteNames(LookupKind.PAYMENT_METHOD, oldName)
            rewriteOrderSources { it.renamingPaymentMethod(oldName, writtenName) }
        }
        savePaymentMethod(writtenName, flags)
        val affectedOrders = orders.rewrite(orders.idsReferencing(LookupKind.PAYMENT_METHOD, oldName)) {
            it.copy(paymentMethod = writtenName).applyingPaymentMethodFlags(flags)
        }
        return PaymentMethodEditResult.Written(catalog(), affectedOrders)
    }

    /**
     * 新增費用項目，已有相同名稱時拒絕
     *
     * @param feeItem 要新增的費用項目，已去掉名稱的頭尾空白並通過檢查
     * @return 寫入後的主檔，沒有受影響的訂單；被拒絕時是原因
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 預設值超出能保存的範圍，或寫入後讀主檔時有值讀不懂時
     */
    fun addFeeItem(feeItem: FeeItemInfo): FeeItemWriteOutcome {
        if (storedFeeItemNames(feeItem.name).isNotEmpty()) {
            return FeeItemWriteOutcome.Rejected(FeeItemRejection.NameAlreadyUsed)
        }
        lookups.insert(feeItem)
        return FeeItemWriteOutcome.Written(catalog(), affectedOrders = emptyList())
    }

    /**
     * 刪除費用項目，並從訂單來源移除；訂單的費用不變
     *
     * @param name 費用項目名稱
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有訂單來源的值讀不懂時
     */
    fun removeFeeItem(name: String) {
        deleteFeeItems(name)
        rewriteOrderSources { it.removingFeeItem(name) }
    }

    /**
     * 以 [edited] 更新費用項目 [base]
     *
     * 改名時一起更新訂單來源與訂單的費用；新名稱已被使用時依 [onCollision] 拒絕或併入。修改或合併
     * 會改變被訂單來源引用的計算方式時也拒絕
     *
     * @param base 呼叫端讀到的費用項目
     * @param edited 表單送出的值，已去掉名稱的頭尾空白並通過檢查
     * @param onCollision 新名稱和另一個費用項目撞名時的處理方式
     * @return 寫入後的主檔與費用跟著改名的訂單；被拒絕時是原因，費用項目和 [base] 不同或已不存在時是衝突
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 費用項目、訂單來源或要改寫的訂單有值讀不懂，
     *     或要寫入的數值超出能保存的範圍時
     */
    fun updateFeeItem(
        base: FeeItemInfo,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): FeeItemWriteOutcome {
        val feeItems = lookups.fetchFeeItems()
        val original = feeItems.firstNamed(base.name) { it.name }
        if (original == null || !original.isUnchanged(since = base)) {
            return FeeItemWriteOutcome.Conflict(original)
        }

        val originalName = base.name
        val orderSources = lookups.fetchOrderSources()
        val lockingSources = original.orderSourcesBlockingCalculationChange(edited, orderSources, collator)
        if (lockingSources.isNotEmpty()) {
            return FeeItemWriteOutcome.Rejected(FeeItemRejection.CalculationLocked(lockingSources))
        }
        if (isSameName(edited.name, originalName)) {
            overwriteFeeItem(edited)
            return FeeItemWriteOutcome.Written(catalog(), affectedOrders = emptyList())
        }

        val existing = feeItems.firstOrNull { isSameName(it.name, edited.name) }
        if (existing == null) {
            deleteFeeItems(originalName)
            lookups.insert(edited)
        } else {
            if (onCollision == FeeItemCollisionPolicy.REFUSE) {
                return FeeItemWriteOutcome.Rejected(FeeItemRejection.NameAlreadyUsed)
            }
            val blockers = original.mergeBlockers(edited, existing, orderSources, collator)
            if (blockers.isNotEmpty()) {
                return FeeItemWriteOutcome.Rejected(FeeItemRejection.CalculationLocked(blockers))
            }
            deleteFeeItems(originalName)
            if (onCollision == FeeItemCollisionPolicy.MERGE_USING_EDITED) overwriteFeeItem(edited)
        }

        val writtenName = existing?.name ?: edited.name
        rewriteOrderSources { it.renamingFeeItem(originalName, writtenName) }
        val affectedOrders = orders.rewrite(orders.idsWithFee(originalName)) {
            it.renamingFeeItem(originalName, writtenName)
        }
        return FeeItemWriteOutcome.Written(catalog(), affectedOrders)
    }

    /**
     * 以 [edited] 更新訂單來源 [base] 並更新訂單
     *
     * 改成另一個訂單來源的名稱時依 [onCollision] 拒絕或併入它，併入後的設定也要通過檢查
     *
     * @param base 呼叫端讀到的訂單來源
     * @param edited 表單送出的值，已去掉名稱的頭尾空白
     * @param onCollision 新名稱和另一個訂單來源撞名時的處理方式
     * @return 寫入後的主檔；被拒絕時是原因，訂單來源和 [base] 不同或已不存在時是衝突
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 費用項目、訂單來源或要改寫的訂單有值讀不懂，
     *     或要寫入的數值超出能保存的範圍時
     */
    fun updateOrderSource(
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): OrderSourceWriteOutcome {
        val original = lookups.fetchOrderSources().firstNamed(base.name) { it.name }
        if (original == null || !original.isUnchanged(since = base)) {
            return OrderSourceWriteOutcome.Conflict(original)
        }
        rejection(edited)?.let { return it }

        val originalName = base.name
        val existing = findOrderSource(edited.name)
        val writtenName = existing?.name ?: edited.name
        val isRenamed = !isSameName(edited.name, originalName)
        val written = when {
            existing == null || !isRenamed -> edited

            onCollision == OrderSourceCollisionPolicy.REFUSE ->
                return OrderSourceWriteOutcome.Rejected(OrderSourceRejection.NameAlreadyUsed)

            else -> existing.merging(edited).also { merged -> rejection(merged)?.let { return it } }
        }
        deleteNames(LookupKind.ORDER_SOURCE, originalName)
        saveOrderSource(written.copy(name = writtenName))
        if (isRenamed) renameInOrders(LookupKind.ORDER_SOURCE, originalName, writtenName)
        return OrderSourceWriteOutcome.Written(catalog())
    }

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增，已有的付款方式保留原本的分類
     *
     * 付款方式的名稱是空白時不寫入；只有訂單來源的名稱是空白時，仍會新增付款方式
     *
     * @param orderSourceName 訂單來源名稱，會先去掉頭尾空白
     * @param addition 付款方式的名稱與分類；名稱會先去掉頭尾空白，分類只在新增付款方式時使用
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 兩個名稱都不是空白，而且有訂單來源的值讀不懂時
     */
    fun addAcceptedPaymentMethod(orderSourceName: String, addition: LookupItemAddition) {
        val paymentMethodName = addition.name.trimmedWhitespace()
        if (paymentMethodName.isEmpty()) return
        insertIfAbsent(LookupKind.PAYMENT_METHOD, paymentMethodName, addition.flags)
        val writtenName = storedNames(LookupKind.PAYMENT_METHOD, paymentMethodName).first()

        val sourceName = orderSourceName.trimmedWhitespace()
        if (sourceName.isEmpty()) return
        val source = findOrderSource(sourceName) ?: OrderSourceInfo(sourceName, emptyList(), emptyList())
        if (source.acceptedPaymentMethods.any { isSameName(it.paymentMethodName, paymentMethodName) }) return
        saveOrderSource(
            source.copy(
                acceptedPaymentMethods = source.acceptedPaymentMethods +
                    AcceptedPaymentMethod(writtenName, fees = emptyList()),
            ),
        )
    }

    /**
     * 以目前的主檔檢查訂單來源的設定
     *
     * @param orderSource 要寫入的訂單來源
     * @return 違反規則時的拒絕結果；全部符合時為 `null`
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有費用項目的值讀不懂時
     */
    private fun rejection(orderSource: OrderSourceInfo): OrderSourceWriteOutcome? = orderSource
        .violation(lookups.fetchFeeItems(), lookups.fetchPaymentMethods())
        ?.let { OrderSourceWriteOutcome.Rejected(OrderSourceRejection.InvalidConfiguration(it)) }

    /**
     * 沒有同一個名稱時新增一筆主檔
     *
     * @param kind 主檔種類
     * @param name 要新增的名稱
     * @param flags 付款方式的分類，其他種類不使用
     */
    private fun insertIfAbsent(
        kind: LookupKind,
        name: String,
        flags: PaymentMethodFlags = NO_FLAGS,
    ) {
        if (storedNames(kind, name).isNotEmpty()) return
        when (kind) {
            LookupKind.ORDER_SOURCE -> lookups.insert(OrderSourceInfo(name, emptyList(), emptyList()))
            LookupKind.CATEGORY -> lookups.insertCategory(name)
            LookupKind.PAYMENT_METHOD -> lookups.insert(PaymentMethodInfo(name, flags))
            LookupKind.RECONCILIATION_STATUS -> lookups.insertReconciliationStatus(name)
        }
    }

    /**
     * 新增付款方式，已存在時只更新分類
     *
     * @param name 付款方式名稱；已有同一個名稱時沿用保存的寫法
     * @param flags 付款方式的分類
     */
    private fun savePaymentMethod(name: String, flags: PaymentMethodFlags) {
        val storedName = storedNames(LookupKind.PAYMENT_METHOD, name).firstOrNull()
        storedName?.let { lookups.delete(LookupKind.PAYMENT_METHOD, it) }
        lookups.insert(PaymentMethodInfo(storedName ?: name, flags))
    }

    /**
     * 新增費用項目，已存在時更新名稱以外的設定
     *
     * @param feeItem 要寫入的費用項目；已有同一個名稱時沿用保存的寫法
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 預設值超出能保存的範圍時
     */
    private fun overwriteFeeItem(feeItem: FeeItemInfo) {
        val storedName = storedFeeItemNames(feeItem.name).firstOrNull()
        storedName?.let(lookups::deleteFeeItem)
        lookups.insert(feeItem.copy(name = storedName ?: feeItem.name))
    }

    /**
     * 新增訂單來源，已存在時整筆取代
     *
     * @param orderSource 要寫入的訂單來源
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有費用的數值超出能保存的範圍時
     */
    private fun saveOrderSource(orderSource: OrderSourceInfo) {
        deleteNames(LookupKind.ORDER_SOURCE, orderSource.name)
        lookups.insert(orderSource)
    }

    /**
     * 找出同一個名稱的訂單來源
     *
     * @param name 要比對的名稱
     * @return 第一個符合的訂單來源；沒有時為 `null`
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有訂單來源的值讀不懂時
     */
    private fun findOrderSource(name: String): OrderSourceInfo? =
        lookups.fetchOrderSources().firstOrNull { isSameName(it.name, name) }

    /**
     * 找出呼叫端讀到的那一筆主檔；舊資料可能有同一個名稱的兩種寫法，逐字相同的優先
     *
     * @param T 主檔的型別
     * @param name 要比對的名稱
     * @param nameOf 取出一筆主檔的名稱
     * @return 名稱逐字相同的那一筆，沒有時是第一個同一個名稱的；都沒有時為 `null`
     */
    private fun <T> List<T>.firstNamed(name: String, nameOf: (T) -> String): T? =
        firstOrNull { nameOf(it) == name } ?: firstOrNull { isSameName(nameOf(it), name) }

    /**
     * 刪除同一個名稱的主檔
     *
     * @param kind 主檔種類
     * @param name 要比對的名稱
     */
    private fun deleteNames(kind: LookupKind, name: String) {
        storedNames(kind, name).forEach { lookups.delete(kind, it) }
    }

    /**
     * 刪除同一個名稱的費用項目
     *
     * @param name 要比對的名稱
     */
    private fun deleteFeeItems(name: String) {
        storedFeeItemNames(name).forEach(lookups::deleteFeeItem)
    }

    /**
     * 找出同一個名稱的費用項目
     *
     * @param name 要比對的名稱
     * @return 保存的寫法；沒有時是空清單
     */
    private fun storedFeeItemNames(name: String): List<String> =
        lookups.fetchFeeItemNames().filter { isSameName(it, name) }

    /**
     * 找出同一個名稱的主檔
     *
     * @param kind 主檔種類
     * @param name 要比對的名稱
     * @return 保存的寫法；沒有時是空清單
     */
    private fun storedNames(kind: LookupKind, name: String): List<String> =
        lookups.fetchNames(kind).filter { isSameName(it, name) }

    /**
     * 改寫每個訂單來源，只寫入有改變的
     *
     * @param rewrite 由目前的訂單來源算出改寫後的內容
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有訂單來源的值讀不懂，或改寫後的費用數值超出能保存的範圍時
     */
    private fun rewriteOrderSources(rewrite: (OrderSourceInfo) -> OrderSourceInfo) {
        for (current in lookups.fetchOrderSources()) {
            val rewritten = rewrite(current)
            if (rewritten != current) saveOrderSource(rewritten)
        }
    }

    /**
     * 把訂單引用的主檔名稱換成新名稱
     *
     * @param kind 主檔種類
     * @param oldName 原本的名稱
     * @param newName 要寫入的名稱
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 要改寫的訂單有讀不懂的欄位時
     */
    private fun renameInOrders(
        kind: LookupKind,
        oldName: String,
        newName: String,
    ) {
        orders.rewrite(orders.idsReferencing(kind, oldName)) { kind.renamingReference(it, oldName, newName) }
    }

    /**
     * 以 [nameKey] 比對兩個名稱
     *
     * @param lhs 名稱
     * @param rhs 另一個名稱
     * @return 是同一個名稱時為 `true`
     */
    private fun isSameName(lhs: String, rhs: String) = nameKey(lhs) == nameKey(rhs)

    /** 固定的預設值 */
    private companion object {

        /** 不是無卡付款也不是銀行匯款的分類 */
        val NO_FLAGS = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
    }
}

/**
 * 檢查費用項目是否還是呼叫端讀到的內容
 *
 * 名稱以 [nameKey] 比對；數值轉成正規化字串後比對，只差尾端的 0 視為相同，其他主檔的比對方式相同
 *
 * @param since 呼叫端讀到的費用項目
 * @return 全部欄位都相同時為 `true`
 */
private fun FeeItemInfo.isUnchanged(since: FeeItemInfo): Boolean = comparableContent() == since.comparableContent()

/**
 * 檢查訂單來源是否還是呼叫端讀到的內容；費用與付款方式的順序也要相同
 *
 * @param since 呼叫端讀到的訂單來源
 * @return 全部欄位都相同時為 `true`
 */
private fun OrderSourceInfo.isUnchanged(since: OrderSourceInfo): Boolean =
    comparableContent() == since.comparableContent()

/**
 * 檢查付款方式是否還是呼叫端讀到的內容
 *
 * @param since 呼叫端讀到的付款方式
 * @return 名稱與分類都相同時為 `true`
 */
private fun PaymentMethodInfo.isUnchanged(since: PaymentMethodInfo): Boolean =
    comparableContent() == since.comparableContent()

/**
 * 轉成可以直接比較的內容
 *
 * @return 名稱換成比對用寫法的費用項目
 */
private fun FeeItemInfo.comparableContent(): RawFeeItem = toRawFeeItem().copy(name = nameKey(name))

/**
 * 轉成可以直接比較的內容
 *
 * @return 自身與引用的名稱都換成比對用寫法的訂單來源
 */
private fun OrderSourceInfo.comparableContent(): RawOrderSource {
    fun comparable(fees: List<RawFeeValue>) = fees.map { it.copy(feeItemName = nameKey(it.feeItemName)) }

    val content = toRawOrderSource()
    return content.copy(
        name = nameKey(content.name),
        fees = comparable(content.fees),
        acceptedPaymentMethods = content.acceptedPaymentMethods.map {
            it.copy(paymentMethodName = nameKey(it.paymentMethodName), fees = comparable(it.fees))
        },
    )
}

/**
 * 轉成可以直接比較的內容
 *
 * @return 名稱換成比對用寫法的付款方式
 */
private fun PaymentMethodInfo.comparableContent(): RawPaymentMethod = toRawPaymentMethod().copy(name = nameKey(name))
