package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.debugsupport.LedgerWriteFault
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.makeFaultyCampaignEdits
import com.leoho.buyledger.shared.debugsupport.makeFaultyLookupEdits
import com.leoho.buyledger.shared.debugsupport.makeFaultyOrderEdits
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import org.koin.dsl.module

/**
 * 讓 [environment] 的主檔、開團與刪除訂單的寫入依 [fault] 失敗，供 UI 測試顯示寫入失敗的畫面
 *
 * 只取代 Store 取得的 [CampaignEdits]、[LookupEdits] 與 [OrderEdits]；讀取、提醒連結與訂單的其他寫入照常使用資料庫，
 * 匯入、切換、比對與寫回直接使用 repository，不受影響。要在建立任何 Store 之前呼叫
 *
 * @param environment 要注入故障的環境
 * @param fault 決定每次寫入要不要失敗
 */
public fun injectLedgerWriteFault(environment: SharedEnvironment, fault: LedgerWriteFault) {
    val campaignEdits = makeFaultyCampaignEdits(environment.koin.get(), fault)
    val lookupEdits = makeFaultyLookupEdits(environment.koin.get(), fault)
    val orderEdits = makeFaultyOrderEdits(environment.koin.get(), fault)
    // 後載入的定義取代原本的註冊
    environment.koin.loadModules(
        listOf(
            module {
                single<CampaignEdits> { campaignEdits }
                single<LookupEdits> { lookupEdits }
                single<OrderEdits> { orderEdits }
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
    val orderEdits = environment.koin.get<OrderEdits>()
    // 名稱與編號都是空字串，沒有注入故障時不改任何資料
    val addition = LookupItemAddition(name = "", flags = PaymentMethodFlags(isCardless = false, isBankTransfer = false))
    val result: PersistenceResult<Any?> = when (target) {
        LedgerWriteTarget.CATEGORY_ADDITION -> lookupEdits.addItem(LookupKind.CATEGORY, addition)
        LedgerWriteTarget.CATEGORY_REMOVAL -> lookupEdits.removeItem(LookupKind.CATEGORY, "")
        LedgerWriteTarget.OTHER_LOOKUP -> lookupEdits.removeFeeItem("")
        LedgerWriteTarget.CAMPAIGN -> campaignEdits.removeCampaign("")
        LedgerWriteTarget.ORDER_REMOVAL -> orderEdits.removeOrder("")
    }
    return result is PersistenceResult.Failure
}
