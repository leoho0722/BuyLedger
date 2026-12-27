package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.presentation.StoreRuntime
import org.koin.dsl.module

/** 標示只給測試使用的入口，取出或取代共用模組自己建立的物件；App 的正式程式不可以 opt in */
@RequiresOptIn(message = "只給測試使用；正式程式從 AndroidSharedEnvironment 建立 Store，不直接讀寫帳本")
@Retention(AnnotationRetention.BINARY)
@Target(AnnotationTarget.CLASS, AnnotationTarget.FUNCTION)
public annotation class SharedTestingApi

/**
 * 畫面的 Store 讀寫帳本時經過的物件
 *
 * @property queryLoader 帳本查詢讀取一次的方式
 * @property orderEdits 畫面使用的訂單寫入
 * @property campaignEdits 畫面使用的開團寫入
 * @property lookupEdits 畫面使用的主檔寫入
 */
@SharedTestingApi
public data class LedgerAccess(
    public val queryLoader: LedgerQueryLoader,
    public val orderEdits: OrderEdits,
    public val campaignEdits: CampaignEdits,
    public val lookupEdits: LookupEdits,
)

/**
 * 取出畫面的 Store 讀寫帳本時經過的物件，供測試準備與檢查資料
 *
 * @return 目前使用的物件；之後以 [replaceLedgerAccess] 取代時不受影響
 */
@SharedTestingApi
public fun AndroidSharedEnvironment.ledgerAccess(): LedgerAccess = LedgerAccess(
    queryLoader = koin.get(),
    orderEdits = koin.get(),
    campaignEdits = koin.get(),
    lookupEdits = koin.get(),
)

/**
 * 取代畫面的 Store 讀寫帳本時經過的物件，供測試模擬讀取與存檔失敗
 *
 * 要在建立任何 Store 之前呼叫：Store 與查詢建立之後不再改變使用的物件
 *
 * @param access 要使用的物件；只換其中幾個時，以 `copy` 修改 [ledgerAccess] 的結果
 */
@SharedTestingApi
public fun AndroidSharedEnvironment.replaceLedgerAccess(access: LedgerAccess) {
    // 後載入的定義取代原本的註冊
    koin.loadModules(
        listOf(
            module {
                single<LedgerQueryLoader> { access.queryLoader }
                single<OrderEdits> { access.orderEdits }
                single<CampaignEdits> { access.campaignEdits }
                single<LookupEdits> { access.lookupEdits }
            },
        ),
    )
}

/**
 * 畫面的 Store 共用的執行環境，測試用它建立自己的 Store
 *
 * @return 這個環境唯一的 [StoreRuntime]
 */
@SharedTestingApi
public fun AndroidSharedEnvironment.storeRuntime(): StoreRuntime = koin.get()
