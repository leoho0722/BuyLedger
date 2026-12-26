package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import org.koin.dsl.module

/** 共用 Store 要執行的寫入，依啟動參數的意思分組 */
public enum class LedgerWriteTarget {

    /** 新增商品類別 */
    CATEGORY_ADDITION,

    /** 刪除商品類別 */
    CATEGORY_REMOVAL,

    /** 其他主檔寫入，含商品類別的改名 */
    OTHER_LOOKUP,

    /** 開團的新增、更新、改名與刪除 */
    CAMPAIGN,
}

/** 決定主檔與開團的每次寫入要不要失敗；由 Swift 實作，啟動參數的意思才只有一份 */
public interface LedgerWriteFault {

    /**
     * 每次寫入之前呼叫一次；要先等待再失敗時，等完才返回
     *
     * @param target 要執行的寫入
     * @return 這次寫入是否失敗；`false` 時照常寫入資料庫
     */
    public suspend fun shouldFail(target: LedgerWriteTarget): Boolean
}

/**
 * 讓 [environment] 的主檔與開團寫入依 [fault] 失敗，供 UI 測試顯示寫入失敗的畫面
 *
 * 只取代 Store 取得的 [CampaignEdits] 與 [LookupEdits]；讀取與提醒連結的寫入照常使用資料庫，匯入、切換、比對與寫回
 * 直接使用 repository，不受影響。要在建立任何 Store 之前呼叫
 *
 * @param environment 要注入故障的環境
 * @param fault 決定每次寫入要不要失敗
 */
public fun injectLedgerWriteFault(environment: SharedEnvironment, fault: LedgerWriteFault) {
    val campaignEdits = FaultyCampaignEdits(environment.koin.get(), fault)
    val lookupEdits = FaultyLookupEdits(environment.koin.get(), fault)
    // 後載入的定義取代原本的 `CampaignEdits` 與 `LookupEdits`
    environment.koin.loadModules(
        listOf(
            module {
                single<CampaignEdits> { campaignEdits }
                single<LookupEdits> { lookupEdits }
            },
        ),
    )
}

/**
 * 透過目前註冊的操作執行一次找不到對象的寫入，供測試確認 [injectLedgerWriteFault] 取代了 Store 取得的操作
 *
 * @param environment 要檢查的環境
 * @param target 要執行的寫入
 * @return 這次寫入是否失敗
 */
public suspend fun probeLedgerWrite(environment: SharedEnvironment, target: LedgerWriteTarget): Boolean {
    val campaignEdits = environment.koin.get<CampaignEdits>()
    val lookupEdits = environment.koin.get<LookupEdits>()
    // 名稱與編號都是空字串，沒有注入故障時不改任何資料
    val addition = LookupItemAddition(name = "", flags = PaymentMethodFlags(isCardless = false, isBankTransfer = false))
    val result: PersistenceResult<Any?> = when (target) {
        LedgerWriteTarget.CATEGORY_ADDITION -> lookupEdits.addItem(LookupKind.CATEGORY, addition)
        LedgerWriteTarget.CATEGORY_REMOVAL -> lookupEdits.removeItem(LookupKind.CATEGORY, "")
        LedgerWriteTarget.OTHER_LOOKUP -> lookupEdits.removeFeeItem("")
        LedgerWriteTarget.CAMPAIGN -> campaignEdits.removeCampaign("")
    }
    return result is PersistenceResult.Failure
}

/**
 * 依 [fault] 回傳注入的寫入失敗，或執行 [write]
 *
 * @param T 寫入回傳值的型別
 * @param target 要執行的寫入
 * @param write 原本的寫入
 * @return 注入的失敗，或 [write] 的結果
 */
private suspend fun <T> LedgerWriteFault.attempt(
    target: LedgerWriteTarget,
    write: suspend () -> PersistenceResult<T>,
): PersistenceResult<T> = if (shouldFail(target)) {
    PersistenceResult.Failure(PersistenceFailure.SaveFailed(IllegalStateException("注入的寫入失敗")))
} else {
    write()
}

/**
 * 寫入依 [fault] 失敗的開團操作，讀取與提醒連結的寫入交給 [delegate]
 *
 * @property delegate 原本的開團操作
 * @property fault 決定每次寫入要不要失敗
 */
private class FaultyCampaignEdits(
    private val delegate: CampaignEdits,
    private val fault: LedgerWriteFault,
) : CampaignEdits by delegate {

    /**
     * 新增或更新開團，可能注入失敗
     *
     * @param campaign 要儲存的開團
     * @param base 編輯前讀到的開團，新增時為 `null`
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun saveCampaign(campaign: Campaign, base: Campaign?): PersistenceResult<CampaignSaveOutcome> =
        fault.attempt(LedgerWriteTarget.CAMPAIGN) { delegate.saveCampaign(campaign, base) }

    /**
     * 改名開團，可能注入失敗
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun renameCampaign(campaign: Campaign, base: Campaign): PersistenceResult<CampaignSaveOutcome> =
        fault.attempt(LedgerWriteTarget.CAMPAIGN) { delegate.renameCampaign(campaign, base) }

    /**
     * 刪除開團，可能注入失敗
     *
     * @param campaignId 要刪除的開團編號
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeCampaign(campaignId: String): PersistenceResult<String?> =
        fault.attempt(LedgerWriteTarget.CAMPAIGN) { delegate.removeCampaign(campaignId) }
}

/**
 * 寫入依 [fault] 失敗的主檔操作，讀取交給 [delegate]
 *
 * @property delegate 原本的主檔操作
 * @property fault 決定每次寫入要不要失敗
 */
private class FaultyLookupEdits(
    private val delegate: LookupEdits,
    private val fault: LedgerWriteFault,
) : LookupEdits by delegate {

    /**
     * 新增主檔項目，可能注入失敗
     *
     * @param kind 主檔的種類
     * @param addition 要新增的名稱與付款方式的分類
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun addItem(kind: LookupKind, addition: LookupItemAddition): PersistenceResult<LookupCatalog> {
        val target = if (kind == LookupKind.CATEGORY) {
            LedgerWriteTarget.CATEGORY_ADDITION
        } else {
            LedgerWriteTarget.OTHER_LOOKUP
        }
        return fault.attempt(target) { delegate.addItem(kind, addition) }
    }

    /**
     * 刪除主檔項目，可能注入失敗
     *
     * @param kind 主檔的種類
     * @param name 要刪除的名稱
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog> {
        val target = if (kind == LookupKind.CATEGORY) {
            LedgerWriteTarget.CATEGORY_REMOVAL
        } else {
            LedgerWriteTarget.OTHER_LOOKUP
        }
        return fault.attempt(target) { delegate.removeItem(kind, name) }
    }

    /**
     * 改名主檔項目，可能注入失敗
     *
     * @param kind 主檔的種類
     * @param rename 原本的名稱與新名稱
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun renameItem(
        kind: LookupManagedKind,
        rename: LookupItemRename,
    ): PersistenceResult<LookupRenameOutcome?> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.renameItem(kind, rename) }

    /**
     * 更新付款方式，可能注入失敗
     *
     * @param base 開啟表單時讀到的付款方式
     * @param newName 新的名稱
     * @param flags 更新後的分類
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun applyPaymentMethodEdit(
        base: PaymentMethodInfo,
        newName: String,
        flags: PaymentMethodFlags,
    ): PersistenceResult<PaymentMethodEditResult?> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.applyPaymentMethodEdit(base, newName, flags) }

    /**
     * 新增費用項目，可能注入失敗
     *
     * @param feeItem 要新增的費用項目
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.addFeeItem(feeItem) }

    /**
     * 刪除費用項目，可能注入失敗
     *
     * @param name 費用項目的名稱
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.removeFeeItem(name) }

    /**
     * 更新費用項目，可能注入失敗
     *
     * @param base 開啟表單時讀到的費用項目
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun updateFeeItem(
        base: FeeItemInfo,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): PersistenceResult<FeeItemWriteOutcome> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.updateFeeItem(base, edited, onCollision) }

    /**
     * 更新訂單來源，可能注入失敗
     *
     * @param base 開啟表單時讀到的訂單來源
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun updateOrderSource(
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): PersistenceResult<OrderSourceWriteOutcome> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.updateOrderSource(base, edited, onCollision) }

    /**
     * 讓訂單來源接受付款方式，可能注入失敗
     *
     * @param orderSourceName 訂單來源的名稱
     * @param addition 付款方式的名稱與分類
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition,
    ): PersistenceResult<LookupCatalog> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.addAcceptedPaymentMethod(orderSourceName, addition) }
}
