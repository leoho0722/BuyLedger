package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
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
 */
internal class LookupEditor(database: LedgerDatabase, private val collator: NameCollator) {

    private val lookups = LookupRecords(database)

    private val orders = OrderRecords(database)

    private val reader = LookupCatalogReader(lookups, collator)

    /** 目前的全部主檔，依名稱排序 */
    fun catalog(): LookupCatalog = reader.readAll()

    /** 新增主檔項目；名稱是空白時不寫入，已有相同名稱時只有付款方式會更新分類 */
    fun addItem(kind: LookupKind, addition: LookupItemAddition) {
        val name = addition.name.trimmedWhitespace()
        when {
            name.isEmpty() -> return
            kind == LookupKind.PAYMENT_METHOD -> savePaymentMethod(name, addition.flags)
            else -> insertIfAbsent(kind, name)
        }
    }

    /** 刪除主檔項目；訂單保留原本的名稱，付款方式另外從訂單來源移除 */
    fun removeItem(kind: LookupKind, name: String) {
        deleteNames(kind, name)
        if (kind == LookupKind.PAYMENT_METHOD) rewriteOrderSources { it.removingPaymentMethod(name) }
    }

    /** 改名並更新訂單；已有 [newName] 時併入它 */
    fun renameItem(kind: LookupKind, oldName: String, newName: String) {
        val writtenName = storedNames(kind, newName).firstOrNull() ?: newName
        deleteNames(kind, oldName)
        insertIfAbsent(kind, writtenName)
        renameInOrders(kind, oldName, writtenName)
    }

    /**
     * 更新付款方式的名稱與分類，並套用到使用它的訂單；已有 [newName] 時併入它，分類改用 [flags]
     *
     * @return 更新後的訂單，不含照片
     */
    fun editPaymentMethod(oldName: String, newName: String, flags: PaymentMethodFlags): List<LedgerOrder> {
        val writtenName = storedNames(LookupKind.PAYMENT_METHOD, newName).firstOrNull() ?: newName
        if (!isSameName(oldName, newName)) {
            deleteNames(LookupKind.PAYMENT_METHOD, oldName)
            rewriteOrderSources { it.renamingPaymentMethod(oldName, writtenName) }
        }
        savePaymentMethod(writtenName, flags)
        return orders.rewrite(orders.idsReferencing(LookupKind.PAYMENT_METHOD, oldName)) {
            it.copy(paymentMethod = writtenName).applyingPaymentMethodFlags(flags)
        }
    }

    /** 新增費用項目，已有相同名稱時拒絕；[feeItem] 已去掉名稱的頭尾空白並通過檢查 */
    fun addFeeItem(feeItem: FeeItemInfo): FeeItemWriteOutcome {
        if (storedFeeItemNames(feeItem.name).isNotEmpty()) {
            return FeeItemWriteOutcome.Rejected(FeeItemRejection.NameAlreadyUsed)
        }
        lookups.insert(feeItem)
        return FeeItemWriteOutcome.Written(catalog(), affectedOrders = emptyList())
    }

    /** 刪除費用項目，並從訂單來源移除；訂單的費用不變 */
    fun removeFeeItem(name: String) {
        deleteFeeItems(name)
        rewriteOrderSources { it.removingFeeItem(name) }
    }

    /** 以 [edited] 更新費用項目 [originalName]，不存在時新增；[edited] 已去掉名稱的頭尾空白並通過檢查 */
    fun updateFeeItem(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): FeeItemWriteOutcome {
        val feeItems = lookups.fetchFeeItems()
        val orderSources = lookups.fetchOrderSources()
        val original = feeItems.firstOrNull { isSameName(it.name, originalName) }

        val lockingSources = original?.orderSourcesBlockingCalculationChange(edited, orderSources, collator).orEmpty()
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
            val blockers = (original ?: edited).mergeBlockers(edited, existing, orderSources, collator)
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

    /** 以 [edited] 更新訂單來源 [originalName] 並更新訂單，不存在時新增；[edited] 已去掉名稱的頭尾空白 */
    fun updateOrderSource(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): OrderSourceWriteOutcome {
        rejection(edited)?.let { return it }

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

    /** [orderSource] 的設定違反規則時的拒絕結果 */
    private fun rejection(orderSource: OrderSourceInfo): OrderSourceWriteOutcome? =
        orderSource.violation(lookups.fetchFeeItems(), lookups.fetchPaymentMethods())
            ?.let { OrderSourceWriteOutcome.Rejected(OrderSourceRejection.InvalidConfiguration(it)) }

    private fun insertIfAbsent(kind: LookupKind, name: String, flags: PaymentMethodFlags = NO_FLAGS) {
        if (storedNames(kind, name).isNotEmpty()) return
        when (kind) {
            LookupKind.ORDER_SOURCE -> lookups.insert(OrderSourceInfo(name, emptyList(), emptyList()))
            LookupKind.CATEGORY -> lookups.insertCategory(name)
            LookupKind.PAYMENT_METHOD -> lookups.insert(PaymentMethodInfo(name, flags))
            LookupKind.RECONCILIATION_STATUS -> lookups.insertReconciliationStatus(name)
        }
    }

    /** 新增付款方式，已存在時只更新分類 */
    private fun savePaymentMethod(name: String, flags: PaymentMethodFlags) {
        val storedName = storedNames(LookupKind.PAYMENT_METHOD, name).firstOrNull()
        storedName?.let { lookups.delete(LookupKind.PAYMENT_METHOD, it) }
        lookups.insert(PaymentMethodInfo(storedName ?: name, flags))
    }

    /** 新增費用項目，已存在時更新名稱以外的設定 */
    private fun overwriteFeeItem(feeItem: FeeItemInfo) {
        val storedName = storedFeeItemNames(feeItem.name).firstOrNull()
        storedName?.let(lookups::deleteFeeItem)
        lookups.insert(feeItem.copy(name = storedName ?: feeItem.name))
    }

    /** 新增訂單來源，已存在時整筆取代 */
    private fun saveOrderSource(orderSource: OrderSourceInfo) {
        deleteNames(LookupKind.ORDER_SOURCE, orderSource.name)
        lookups.insert(orderSource)
    }

    private fun findOrderSource(name: String): OrderSourceInfo? =
        lookups.fetchOrderSources().firstOrNull { isSameName(it.name, name) }

    private fun deleteNames(kind: LookupKind, name: String) {
        storedNames(kind, name).forEach { lookups.delete(kind, it) }
    }

    private fun deleteFeeItems(name: String) {
        storedFeeItemNames(name).forEach(lookups::deleteFeeItem)
    }

    private fun storedFeeItemNames(name: String): List<String> =
        lookups.fetchFeeItemNames().filter { isSameName(it, name) }

    /** 和 [name] 是同一個名稱的主檔，回傳保存的寫法 */
    private fun storedNames(kind: LookupKind, name: String): List<String> =
        lookups.fetchNames(kind).filter { isSameName(it, name) }

    /** 以 [rewrite] 改寫每個訂單來源，只寫入有改變的 */
    private fun rewriteOrderSources(rewrite: (OrderSourceInfo) -> OrderSourceInfo) {
        for (current in lookups.fetchOrderSources()) {
            val rewritten = rewrite(current)
            if (rewritten != current) saveOrderSource(rewritten)
        }
    }

    private fun renameInOrders(kind: LookupKind, oldName: String, newName: String) {
        orders.rewrite(orders.idsReferencing(kind, oldName)) { kind.renamingReference(it, oldName, newName) }
    }

    private fun isSameName(lhs: String, rhs: String) = nameKey(lhs) == nameKey(rhs)

    private companion object {

        val NO_FLAGS = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
    }
}
