package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.editorValue
import com.leoho.buyledger.shared.domain.savedValue

// 訂單來源表單的輸入：可選的費用項目與付款方式、各項修改，以及要保存的訂單來源

/**
 * 表單上一筆費用的輸入
 *
 * @property feeItemName 費用項目名稱
 * @property input 輸入的數值：比例是百分比，固定金額是新台幣金額
 */
internal data class FeeDraft(val feeItemName: String, val input: BigDecimal)

/**
 * 表單上一個接受的付款方式的輸入
 *
 * @property paymentMethodName 付款方式名稱
 * @property fees 底下的費用
 * @property savedFees 開啟表單時這一列保存的費用，改選付款方式後仍跟著這一列，用來判斷費率有沒有改動；新增的列是空的
 */
internal data class PaymentMethodDraft(
    val paymentMethodName: String,
    val fees: List<FeeDraft>,
    val savedFees: List<FeeItemValue>,
)

/**
 * 訂單來源表單的輸入
 *
 * @property base 開啟表單時的訂單來源
 * @property catalog 開啟表單時的主檔，可選項目與數值的算法都以它為準
 * @property orderSourceNames 最近一次讀到的訂單來源名稱，開啟表單後由訂閱更新；撞名的判斷以它為準
 * @property name 輸入中的名稱
 * @property fees 訂單來源自身的費用
 * @property acceptedPaymentMethods 接受的付款方式
 */
internal data class OrderSourceDraft(
    val base: OrderSourceInfo,
    val catalog: LookupCatalog,
    val orderSourceNames: List<String>,
    val name: String,
    val fees: List<FeeDraft>,
    val acceptedPaymentMethods: List<PaymentMethodDraft>,
)

/**
 * 開啟表單時的輸入，比例以百分比顯示
 *
 * @param base 要編輯的訂單來源
 * @param catalog 和 [base] 同一次讀到的主檔
 * @return 內容和 [base] 相同的輸入
 */
internal fun draftOf(base: OrderSourceInfo, catalog: LookupCatalog): OrderSourceDraft = OrderSourceDraft(
    base = base,
    catalog = catalog,
    orderSourceNames = catalog.orderSourceNames,
    name = base.name,
    fees = base.fees.map(catalog::editorDraft),
    acceptedPaymentMethods = base.acceptedPaymentMethods.map { accepted ->
        PaymentMethodDraft(accepted.paymentMethodName, accepted.fees.map(catalog::editorDraft), accepted.fees)
    },
)

/**
 * 費用項目的計算方式
 *
 * @param feeItemName 費用項目名稱
 * @return 主檔的計算方式；主檔沒有這個費用項目時是固定金額
 */
internal fun LookupCatalog.calculationOf(feeItemName: String): FeeCalculation =
    feeItem(feeItemName)?.calculation ?: FeeCalculation.FIXED_AMOUNT

/**
 * 草稿組成的訂單來源，名稱去掉前後空白
 *
 * @return 要保存的內容；沒改動的既有費率維持原值
 */
internal fun OrderSourceDraft.candidate(): OrderSourceInfo = OrderSourceInfo(
    name = name.trimmedWhitespace(),
    fees = fees.map { savedFee(it, base.fees) },
    acceptedPaymentMethods = acceptedPaymentMethods.map { method ->
        AcceptedPaymentMethod(method.paymentMethodName, method.fees.map { savedFee(it, method.savedFees) })
    },
)

/**
 * 自身費用可選的費用項目：排除自身費用已有的 ([current] 除外) 與任一付款方式已有的
 *
 * @param collator 名稱的排序規則
 * @param current 正在改選那一列的費用項目名稱；新增時是 `null`
 * @return 依名稱排序的費用項目名稱
 */
internal fun OrderSourceDraft.feeOptions(collator: NameCollator, current: String?): List<String> {
    val excluded = keys(fees.map { it.feeItemName }, current) +
        acceptedPaymentMethods.flatMap { it.fees }.map { nameKey(it.feeItemName) }
    return catalog.feeItems.map { it.name }.sortedExcluding(excluded, collator)
}

/**
 * 付款方式底下費用可選的費用項目：排除自身費用已有的與同一付款方式已有的 ([current] 除外)
 *
 * @param collator 名稱的排序規則
 * @param paymentMethodName 付款方式名稱
 * @param current 正在改選那一列的費用項目名稱；新增時是 `null`
 * @return 依名稱排序的費用項目名稱
 */
internal fun OrderSourceDraft.paymentFeeOptions(
    collator: NameCollator,
    paymentMethodName: String,
    current: String?,
): List<String> {
    val sameMethod = acceptedPaymentMethods
        .firstOrNull { nameKey(it.paymentMethodName) == nameKey(paymentMethodName) }
        ?.fees
        .orEmpty()
        .map { it.feeItemName }
    val excluded = keys(fees.map { it.feeItemName }, current = null) + keys(sameMethod, current)
    return catalog.feeItems.map { it.name }.sortedExcluding(excluded, collator)
}

/**
 * 可以接受的付款方式：排除已接受的 ([current] 除外)
 *
 * @param collator 名稱的排序規則
 * @param current 正在改選那一列的付款方式名稱；新增時是 `null`
 * @return 依名稱排序的付款方式名稱
 */
internal fun OrderSourceDraft.paymentMethodOptions(collator: NameCollator, current: String?): List<String> {
    val excluded = keys(acceptedPaymentMethods.map { it.paymentMethodName }, current)
    return catalog.paymentMethods.map { it.name }.sortedExcluding(excluded, collator)
}

/**
 * 加入一筆自身費用，帶入排序最前的可用費用項目與它的預設值
 *
 * @param collator 名稱的排序規則
 * @return 沒有可用的費用項目時不變
 */
internal fun OrderSourceDraft.addingFee(collator: NameCollator): OrderSourceDraft {
    val item = feeOptions(collator, current = null).firstOrNull()?.let(catalog::feeItem) ?: return this
    return copy(fees = fees + item.defaultDraft())
}

/**
 * 刪除一筆自身費用
 *
 * @param feeItemName 費用項目名稱
 * @return 其餘的輸入不變
 */
internal fun OrderSourceDraft.removingFee(feeItemName: String): OrderSourceDraft =
    copy(fees = fees.without(feeItemName))

/**
 * 改選一筆自身費用的費用項目，數值換成新項目的預設值
 *
 * @param previous 原本的費用項目名稱
 * @param selected 改選的費用項目名稱
 * @return 主檔沒有 [selected] 時不變
 */
internal fun OrderSourceDraft.selectingFeeItem(previous: String, selected: String): OrderSourceDraft {
    val item = catalog.feeItem(selected) ?: return this
    return copy(fees = fees.replacing(previous) { item.defaultDraft() })
}

/**
 * 修改一筆自身費用的數值
 *
 * @param feeItemName 費用項目名稱
 * @param input 輸入的數值
 * @return 修改後的輸入
 */
internal fun OrderSourceDraft.typingFee(feeItemName: String, input: BigDecimal): OrderSourceDraft =
    copy(fees = fees.replacing(feeItemName) { it.copy(input = input) })

/**
 * 加入排序最前的可用付款方式
 *
 * @param collator 名稱的排序規則
 * @return 沒有可用的付款方式時不變
 */
internal fun OrderSourceDraft.addingPaymentMethod(collator: NameCollator): OrderSourceDraft {
    val method = paymentMethodOptions(collator, current = null).firstOrNull() ?: return this
    val added = PaymentMethodDraft(method, fees = emptyList(), savedFees = emptyList())
    return copy(acceptedPaymentMethods = acceptedPaymentMethods + added)
}

/**
 * 移除一個接受的付款方式
 *
 * @param paymentMethodName 付款方式名稱
 * @return 其餘的輸入不變
 */
internal fun OrderSourceDraft.removingPaymentMethod(paymentMethodName: String): OrderSourceDraft {
    val key = nameKey(paymentMethodName)
    return copy(acceptedPaymentMethods = acceptedPaymentMethods.filter { nameKey(it.paymentMethodName) != key })
}

/**
 * 改選接受的付款方式，底下的費用與開啟時的費用不變
 *
 * @param previous 原本的付款方式名稱
 * @param selected 改選的付款方式名稱
 * @return 修改後的輸入
 */
internal fun OrderSourceDraft.selectingPaymentMethod(previous: String, selected: String): OrderSourceDraft =
    updatingPaymentMethod(previous) { it.copy(paymentMethodName = selected) }

/**
 * 在付款方式底下加入排序最前的可用費用項目
 *
 * @param collator 名稱的排序規則
 * @param paymentMethodName 付款方式名稱
 * @return 沒有可用的費用項目時不變
 */
internal fun OrderSourceDraft.addingPaymentFee(collator: NameCollator, paymentMethodName: String): OrderSourceDraft {
    val item = paymentFeeOptions(collator, paymentMethodName, current = null).firstOrNull()?.let(catalog::feeItem)
        ?: return this
    return updatingPaymentMethod(paymentMethodName) { it.copy(fees = it.fees + item.defaultDraft()) }
}

/**
 * 刪除付款方式底下的一筆費用，付款方式保留
 *
 * @param paymentMethodName 付款方式名稱
 * @param feeItemName 費用項目名稱
 * @return 修改後的輸入
 */
internal fun OrderSourceDraft.removingPaymentFee(paymentMethodName: String, feeItemName: String): OrderSourceDraft =
    updatingPaymentMethod(paymentMethodName) { it.copy(fees = it.fees.without(feeItemName)) }

/**
 * 改選付款方式底下那一筆費用的費用項目
 *
 * @param paymentMethodName 付款方式名稱
 * @param previous 原本的費用項目名稱
 * @param selected 改選的費用項目名稱
 * @return 主檔沒有 [selected] 時不變
 */
internal fun OrderSourceDraft.selectingPaymentFeeItem(
    paymentMethodName: String,
    previous: String,
    selected: String,
): OrderSourceDraft {
    val item = catalog.feeItem(selected) ?: return this
    return updatingPaymentMethod(paymentMethodName) { method ->
        method.copy(fees = method.fees.replacing(previous) { item.defaultDraft() })
    }
}

/**
 * 修改付款方式底下費用的數值
 *
 * @param paymentMethodName 付款方式名稱
 * @param feeItemName 費用項目名稱
 * @param input 輸入的數值
 * @return 修改後的輸入
 */
internal fun OrderSourceDraft.typingPaymentFee(
    paymentMethodName: String,
    feeItemName: String,
    input: BigDecimal,
): OrderSourceDraft = updatingPaymentMethod(paymentMethodName) { method ->
    method.copy(fees = method.fees.replacing(feeItemName) { it.copy(input = input) })
}

/**
 * 找出費用項目
 *
 * @param name 費用項目名稱
 * @return [nameKey] 相同的第一個費用項目；沒有時為 `null`
 */
private fun LookupCatalog.feeItem(name: String): FeeItemInfo? {
    val key = nameKey(name)
    return feeItems.firstOrNull { nameKey(it.name) == key }
}

/**
 * 保存的一筆費用換成輸入
 *
 * @param saved 保存的費用
 * @return 費用項目名稱與輸入的數值，比例以百分比表示
 */
private fun LookupCatalog.editorDraft(saved: FeeItemValue): FeeDraft =
    FeeDraft(saved.feeItemName, calculationOf(saved.feeItemName).editorValue(saved.value))

/**
 * 新加入一筆費用時的輸入
 *
 * @return 名稱與預設值，比例以百分比表示
 */
private fun FeeItemInfo.defaultDraft(): FeeDraft = FeeDraft(name, calculation.editorValue(defaultValue))

/**
 * 輸入的一筆費用換成要保存的費用
 *
 * @param draft 輸入
 * @param saved 同一個清單開啟表單時保存的費用
 * @return 要保存的費用
 */
private fun OrderSourceDraft.savedFee(draft: FeeDraft, saved: List<FeeItemValue>): FeeItemValue {
    val key = nameKey(draft.feeItemName)
    val opened = saved.firstOrNull { nameKey(it.feeItemName) == key }?.value
    return FeeItemValue(
        draft.feeItemName,
        catalog.calculationOf(draft.feeItemName).savedValue(inputValue = draft.input, openedValue = opened),
    )
}

/**
 * 名稱清單的比對鍵
 *
 * @param names 名稱
 * @param current 不列入的名稱
 * @return [names] 扣掉 [current] 的 [nameKey]
 */
private fun keys(names: List<String>, current: String?): Set<String> {
    val currentKey = current?.let(::nameKey)
    return names.map(::nameKey).filter { it != currentKey }.toSet()
}

/**
 * 依名稱排序並排除指定的名稱
 *
 * @param excluded 要排除的名稱的 [nameKey]
 * @param collator 名稱的排序規則
 * @return 其餘的名稱
 */
private fun List<String>.sortedExcluding(excluded: Set<String>, collator: NameCollator): List<String> =
    filter { nameKey(it) !in excluded }.sortedWith(LookupNameOrdering(collator))

/**
 * 移除指定費用項目的費用
 *
 * @param feeItemName 費用項目名稱
 * @return 其餘的費用，順序不變
 */
private fun List<FeeDraft>.without(feeItemName: String): List<FeeDraft> {
    val key = nameKey(feeItemName)
    return filter { nameKey(it.feeItemName) != key }
}

/**
 * 修改指定費用項目的費用
 *
 * @param feeItemName 費用項目名稱
 * @param change 由原本的費用算出新的費用
 * @return 其餘的費用不變
 */
private fun List<FeeDraft>.replacing(feeItemName: String, change: (FeeDraft) -> FeeDraft): List<FeeDraft> {
    val key = nameKey(feeItemName)
    return map { if (nameKey(it.feeItemName) == key) change(it) else it }
}

/**
 * 修改指定的付款方式
 *
 * @param paymentMethodName 付款方式名稱
 * @param change 由原本的付款方式算出新的付款方式
 * @return 沒有這個付款方式時不變
 */
private fun OrderSourceDraft.updatingPaymentMethod(
    paymentMethodName: String,
    change: (PaymentMethodDraft) -> PaymentMethodDraft,
): OrderSourceDraft {
    val key = nameKey(paymentMethodName)
    return copy(
        acceptedPaymentMethods = acceptedPaymentMethods.map {
            if (nameKey(it.paymentMethodName) == key) change(it) else it
        },
    )
}
