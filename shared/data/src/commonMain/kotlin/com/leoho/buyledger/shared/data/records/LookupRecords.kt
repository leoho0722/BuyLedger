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
 * 讀出的順序是名稱的位元組順序，畫面需要的排序由 [LookupCatalogReader] 處理
 *
 * @param database 已開啟的資料庫
 */
internal class LookupRecords(database: LedgerDatabase) {

    /** 主檔的查詢 */
    private val queries = database.lookupQueries

    /**
     * 讀取一種主檔的名稱
     *
     * @param kind 主檔種類
     * @return 保存的名稱，依位元組順序
     */
    fun fetchNames(kind: LookupKind): List<String> = when (kind) {
        LookupKind.ORDER_SOURCE -> queries.selectOrderSourceNames().executeAsList()
        LookupKind.CATEGORY -> fetchCategories()
        LookupKind.PAYMENT_METHOD -> fetchPaymentMethods().map { it.name }
        LookupKind.RECONCILIATION_STATUS -> fetchReconciliationStatuses()
    }

    /**
     * 刪除一筆主檔，訂單來源的設定會一起刪除
     *
     * @param kind 主檔種類
     * @param name 要和保存的名稱逐字相同
     */
    fun delete(kind: LookupKind, name: String) {
        when (kind) {
            LookupKind.ORDER_SOURCE -> queries.deleteOrderSource(name)
            LookupKind.CATEGORY -> queries.deleteCategory(name)
            LookupKind.PAYMENT_METHOD -> queries.deletePaymentMethod(name)
            LookupKind.RECONCILIATION_STATUS -> queries.deleteReconciliationStatus(name)
        }
    }

    /**
     * 讀取全部商品類別
     *
     * @return 類別名稱，依位元組順序
     */
    fun fetchCategories(): List<String> = queries.selectCategoryNames().executeAsList()

    /**
     * 寫入一個商品類別
     *
     * @param name 類別名稱，不可以和保存的名稱逐字相同
     */
    fun insertCategory(name: String) {
        queries.insertCategory(name)
    }

    /**
     * 讀取全部付款方式
     *
     * @return 付款方式的名稱與分類，依名稱的位元組順序
     */
    fun fetchPaymentMethods(): List<PaymentMethodInfo> = queries
        .selectPaymentMethods { name, isCardless, isBankTransfer ->
            PaymentMethodInfo(name, PaymentMethodFlags(isCardless, isBankTransfer))
        }.executeAsList()

    /**
     * 寫入一個付款方式
     *
     * @param paymentMethod 要寫入的付款方式，名稱不可以和保存的名稱逐字相同
     */
    fun insert(paymentMethod: PaymentMethodInfo) {
        queries.insertPaymentMethod(
            PaymentMethod(paymentMethod.name, paymentMethod.flags.isCardless, paymentMethod.flags.isBankTransfer),
        )
    }

    /**
     * 讀取全部對帳狀態
     *
     * @return 對帳狀態名稱，依位元組順序
     */
    fun fetchReconciliationStatuses(): List<String> = queries.selectReconciliationStatusNames().executeAsList()

    /**
     * 寫入一個對帳狀態
     *
     * @param name 對帳狀態名稱，不可以和保存的名稱逐字相同
     */
    fun insertReconciliationStatus(name: String) {
        queries.insertReconciliationStatus(name)
    }

    /**
     * 讀取全部費用項目
     *
     * @return 依名稱的位元組順序
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有欄位的值讀不懂時
     */
    fun fetchFeeItems(): List<FeeItemInfo> = queries.selectFeeItems().executeAsList().map { row ->
        val values = RecordValues("FeeItem", row.name)
        FeeItemInfo(
            name = row.name,
            calculation = values.storedValue("calculation", row.calculation),
            rateBase = values.storedValue("rateBase", row.rateBase),
            rounding = values.storedValue("rounding", row.rounding),
            defaultValue = values.decimal("defaultValue", row.defaultValue),
            appliesToNewOrders = row.appliesToNewOrders,
        )
    }

    /**
     * 只讀費用項目的名稱；其他欄位讀不懂時也讀得到
     *
     * @return 保存的名稱，依位元組順序
     */
    fun fetchFeeItemNames(): List<String> = queries.selectFeeItemNames().executeAsList()

    /**
     * 寫入一個費用項目
     *
     * @param feeItem 要寫入的費用項目，名稱不可以和保存的名稱逐字相同
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 預設值超出能保存的範圍時
     */
    fun insert(feeItem: FeeItemInfo) {
        queries.insertFeeItem(
            FeeItem(
                name = feeItem.name,
                calculation = feeItem.calculation.storedValue,
                rateBase = feeItem.rateBase.storedValue,
                rounding = feeItem.rounding.storedValue,
                defaultValue = RecordValues("FeeItem", feeItem.name)
                    .storedDecimal("defaultValue", feeItem.defaultValue),
                appliesToNewOrders = feeItem.appliesToNewOrders,
            ),
        )
    }

    /**
     * 刪除一個費用項目
     *
     * @param name 要和保存的名稱逐字相同
     */
    fun deleteFeeItem(name: String) {
        queries.deleteFeeItem(name)
    }

    /**
     * 讀取全部訂單來源與它們的費用、接受的付款方式
     *
     * @return 依名稱的位元組順序；費用與付款方式依保存的順序
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有費用的數值讀不懂時
     */
    fun fetchOrderSources(): List<OrderSourceInfo> {
        val fees = queries.selectOrderSourceFees().executeAsList().groupBy { it.orderSourceName }
        val paymentMethods = queries.selectAcceptedPaymentMethods().executeAsList().groupBy { it.orderSourceName }
        val paymentMethodFees = queries
            .selectAcceptedPaymentMethodFees()
            .executeAsList()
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

    /**
     * 寫入一個訂單來源與它的費用、接受的付款方式
     *
     * @param orderSource 要寫入的訂單來源，名稱不可以和保存的名稱逐字相同；清單依目前的順序保存
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有費用的數值超出能保存的範圍時
     */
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
