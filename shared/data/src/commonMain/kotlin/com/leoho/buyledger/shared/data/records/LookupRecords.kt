package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.schema.FeeItem
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.data.schema.OrderSourceAcceptedPaymentMethod
import com.leoho.buyledger.shared.data.schema.OrderSourceAcceptedPaymentMethodFee
import com.leoho.buyledger.shared.data.schema.OrderSourceFee
import com.leoho.buyledger.shared.data.schema.PaymentMethod
import com.leoho.buyledger.shared.domain.LookupKind

/**
 * 主檔在資料庫的讀寫；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用
 *
 * 讀出的順序是名稱的位元組順序，畫面需要的排序由 repository 決定
 */
internal class LookupRecords(database: LedgerDatabase) {

    private val queries = database.lookupQueries

    /** [kind] 保存的名稱 */
    fun fetchNames(kind: LookupKind): List<String> = when (kind) {
        LookupKind.ORDER_SOURCE -> queries.selectOrderSourceNames().executeAsList()
        LookupKind.CATEGORY -> fetchCategories()
        LookupKind.PAYMENT_METHOD -> fetchPaymentMethods().map { it.name }
        LookupKind.RECONCILIATION_STATUS -> fetchReconciliationStatuses()
    }

    /** 刪除一筆主檔；[name] 要和保存的名稱逐字相同，訂單來源的設定會一起刪除 */
    fun delete(kind: LookupKind, name: String) {
        when (kind) {
            LookupKind.ORDER_SOURCE -> queries.deleteOrderSource(name)
            LookupKind.CATEGORY -> queries.deleteCategory(name)
            LookupKind.PAYMENT_METHOD -> queries.deletePaymentMethod(name)
            LookupKind.RECONCILIATION_STATUS -> queries.deleteReconciliationStatus(name)
        }
    }

    fun fetchCategories(): List<String> = queries.selectCategoryNames().executeAsList()

    fun insertCategory(name: String) {
        queries.insertCategory(name)
    }

    fun fetchPaymentMethods(): List<PaymentMethodInfo> = queries.selectPaymentMethods { name, isCardless, isBankTransfer ->
        PaymentMethodInfo(name, PaymentMethodFlags(isCardless, isBankTransfer))
    }.executeAsList()

    fun insert(paymentMethod: PaymentMethodInfo) {
        queries.insertPaymentMethod(
            PaymentMethod(paymentMethod.name, paymentMethod.flags.isCardless, paymentMethod.flags.isBankTransfer),
        )
    }

    fun fetchReconciliationStatuses(): List<String> = queries.selectReconciliationStatusNames().executeAsList()

    fun insertReconciliationStatus(name: String) {
        queries.insertReconciliationStatus(name)
    }

    fun fetchFeeItems(): List<FeeItemInfo> = queries.selectFeeItems().executeAsList().map { row ->
        val values = RecordValues("FeeItem", row.name)
        FeeItemInfo(
            name = row.name,
            calculation = values.rawValue("calculation", row.calculation),
            rateBase = values.rawValue("rateBase", row.rateBase),
            rounding = values.rawValue("rounding", row.rounding),
            defaultValue = values.decimal("defaultValue", row.defaultValue),
            appliesToNewOrders = row.appliesToNewOrders,
        )
    }

    /** 保存的費用項目名稱；其他欄位讀不懂時也讀得到 */
    fun fetchFeeItemNames(): List<String> = queries.selectFeeItemNames().executeAsList()

    fun insert(feeItem: FeeItemInfo) {
        queries.insertFeeItem(
            FeeItem(
                name = feeItem.name,
                calculation = feeItem.calculation.rawValue,
                rateBase = feeItem.rateBase.rawValue,
                rounding = feeItem.rounding.rawValue,
                defaultValue = RecordValues("FeeItem", feeItem.name).storedDecimal("defaultValue", feeItem.defaultValue),
                appliesToNewOrders = feeItem.appliesToNewOrders,
            ),
        )
    }

    /** 刪除一個費用項目；[name] 要和保存的名稱逐字相同 */
    fun deleteFeeItem(name: String) {
        queries.deleteFeeItem(name)
    }

    fun fetchOrderSources(): List<OrderSourceInfo> {
        val fees = queries.selectOrderSourceFees().executeAsList().groupBy { it.orderSourceName }
        val paymentMethods = queries.selectAcceptedPaymentMethods().executeAsList().groupBy { it.orderSourceName }
        val paymentMethodFees = queries.selectAcceptedPaymentMethodFees().executeAsList()
            .groupBy { it.orderSourceName to it.paymentMethodPosition }
        return queries.selectOrderSourceNames().executeAsList().map { name ->
            val feeValues = RecordValues("OrderSourceFee", name)
            val paymentMethodFeeValues = RecordValues("OrderSourceAcceptedPaymentMethodFee", name)
            OrderSourceInfo(
                name = name,
                fees = fees[name].orEmpty().map { FeeItemValue(it.feeItemName, feeValues.decimal("value", it.value_)) },
                acceptedPaymentMethods = paymentMethods[name].orEmpty().map { method ->
                    AcceptedPaymentMethod(
                        paymentMethodName = method.paymentMethodName,
                        fees = paymentMethodFees[name to method.position].orEmpty().map {
                            FeeItemValue(it.feeItemName, paymentMethodFeeValues.decimal("value", it.value_))
                        },
                    )
                },
            )
        }
    }

    fun insert(orderSource: OrderSourceInfo) {
        val name = orderSource.name
        val feeValues = RecordValues("OrderSourceFee", name)
        val paymentMethodFeeValues = RecordValues("OrderSourceAcceptedPaymentMethodFee", name)
        queries.insertOrderSource(name)
        orderSource.fees.forEachIndexed { index, fee ->
            queries.insertOrderSourceFee(
                OrderSourceFee(name, index.toLong(), fee.feeItemName, feeValues.storedDecimal("value", fee.value)),
            )
        }
        orderSource.acceptedPaymentMethods.forEachIndexed { methodIndex, method ->
            queries.insertAcceptedPaymentMethod(
                OrderSourceAcceptedPaymentMethod(name, methodIndex.toLong(), method.paymentMethodName),
            )
            method.fees.forEachIndexed { index, fee ->
                queries.insertAcceptedPaymentMethodFee(
                    OrderSourceAcceptedPaymentMethodFee(
                        orderSourceName = name,
                        paymentMethodPosition = methodIndex.toLong(),
                        position = index.toLong(),
                        feeItemName = fee.feeItemName,
                        value_ = paymentMethodFeeValues.storedDecimal("value", fee.value),
                    ),
                )
            }
        }
    }
}
