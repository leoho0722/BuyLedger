package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy

/**
 * 畫面修改主檔時使用的操作：取得編輯的基底、確認影響的訂單數，以及寫入
 *
 * 顯示用的內容由 [LedgerQueries] 訂閱；訂閱收到的內容可能比剛完成的寫入舊，不能當編輯的基底
 */
public interface LookupEdits {

    /**
     * 讀取全部主檔，排在先前送出的寫入之後；[ExclusiveWork] 內不可以呼叫，會永遠等不到
     *
     * @return 讀到的主檔與失敗原因，規則和 [LookupRepository.fetchCatalog] 相同
     */
    public suspend fun fetchCurrentCatalog(): LookupCatalogReadResult

    /**
     * 計算使用指定付款方式的訂單數
     *
     * @param paymentMethod 付款方式的名稱
     * @return 使用它的訂單數
     */
    public suspend fun countOrders(paymentMethod: String): PersistenceResult<Int>

    /**
     * 新增主檔項目
     *
     * @param kind 主檔的種類
     * @param addition 要新增的名稱與付款方式的分類
     * @return 寫入後的主檔
     */
    public suspend fun addItem(kind: LookupKind, addition: LookupItemAddition): PersistenceResult<LookupCatalog>

    /**
     * 刪除主檔項目
     *
     * @param kind 主檔的種類
     * @param name 要刪除的名稱
     * @return 刪除後的主檔
     */
    public suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog>

    /**
     * 改名並更新訂單；新名稱已存在時併入它
     *
     * @param kind 主檔的種類
     * @param rename 原本的名稱與新名稱
     * @return 寫入的結果；新名稱是空白或沒有改變時為 `null`
     */
    public suspend fun renameItem(
        kind: LookupManagedKind,
        rename: LookupItemRename,
    ): PersistenceResult<LookupRenameOutcome?>

    /**
     * 更新付款方式的名稱與分類，並套用到使用它的訂單
     *
     * @param base 開啟表單時讀到的付款方式
     * @param newName 新的名稱
     * @param flags 更新後的分類
     * @return 寫入的結果；[newName] 是空白時為 `null`
     */
    public suspend fun applyPaymentMethodEdit(
        base: PaymentMethodInfo,
        newName: String,
        flags: PaymentMethodFlags,
    ): PersistenceResult<PaymentMethodEditResult?>

    /**
     * 新增費用項目
     *
     * @param feeItem 要新增的費用項目
     * @return 寫入的結果；被拒絕時帶原因
     */
    public suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome>

    /**
     * 刪除費用項目，並從訂單來源移除
     *
     * @param name 費用項目的名稱
     * @return 刪除後的主檔
     */
    public suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog>

    /**
     * 更新費用項目，改名時一起更新訂單來源與訂單的費用
     *
     * @param base 開啟表單時讀到的費用項目
     * @param edited 更新後的內容
     * @param onCollision 新名稱和另一個費用項目撞名時的處理方式
     * @return 寫入的結果；被拒絕時帶原因，衝突時帶目前的內容
     */
    public suspend fun updateFeeItem(
        base: FeeItemInfo,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): PersistenceResult<FeeItemWriteOutcome>

    /**
     * 更新訂單來源，改名時一起更新訂單
     *
     * @param base 開啟表單時讀到的訂單來源
     * @param edited 更新後的內容
     * @param onCollision 新名稱和另一個訂單來源撞名時的處理方式
     * @return 寫入的結果；被拒絕時帶原因，衝突時帶目前的內容
     */
    public suspend fun updateOrderSource(
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): PersistenceResult<OrderSourceWriteOutcome>

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增
     *
     * @param orderSourceName 訂單來源的名稱
     * @param addition 付款方式的名稱與分類
     * @return 寫入後的主檔
     */
    public suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition,
    ): PersistenceResult<LookupCatalog>
}
