package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.debugsupport.LedgerContentReader
import com.leoho.buyledger.shared.debugsupport.LedgerContentWriter
import com.leoho.buyledger.shared.debugsupport.LedgerPhotoReader
import com.leoho.buyledger.shared.debugsupport.makeContentReader
import com.leoho.buyledger.shared.debugsupport.makeContentWriter
import com.leoho.buyledger.shared.debugsupport.makePhotoReader

/**
 * 建立讓測試放進或移除 [environment] 共用資料庫內容的寫入器
 *
 * 和 Store 使用同一個寫入器，寫入之後已經建立的 Store 會收到變更；要在開啟資料庫之後使用
 *
 * @param environment 要寫入的環境
 * @return 新的 [LedgerContentWriter]
 */
public fun makeLedgerContentWriter(environment: SharedEnvironment): LedgerContentWriter =
    with(environment.koin) { makeContentWriter(get(), get(), get(), get()) }

/**
 * 建立讓測試讀回 [environment] 共用資料庫內容的物件
 *
 * 可以在開啟資料庫之前建立，這時讀取的結果是失敗
 *
 * @param environment 要讀取的環境
 * @return 新的 [LedgerContentReader]
 */
public fun makeLedgerContentReader(environment: SharedEnvironment): LedgerContentReader =
    with(environment.koin) { makeContentReader(get(), get(), get()) }

/**
 * 建立讓測試讀回 [environment] 訂單照片檔的物件；要在開啟資料庫之後使用
 *
 * @param environment 要讀取的環境
 * @return 新的 [LedgerPhotoReader]
 */
public fun makeLedgerPhotoReader(environment: SharedEnvironment): LedgerPhotoReader =
    makePhotoReader(environment.koin.get())
