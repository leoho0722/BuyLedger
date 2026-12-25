package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.debugsupport.LedgerSeeder
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.debugsupport.SeedResult

/**
 * 把 UI 測試的種子直接寫進 [environment] 的共用資料庫，並標記為已切換、今天已比對
 *
 * 還沒有資料庫時會建立；已經放過種子時保留原本的內容。要在開始啟動準備與建立任何 Store 之前完成
 *
 * @param environment 要放種子的環境；日期與記錄的時間都來自它的時鐘
 * @param profile 種子的組合
 * @return 寫入的結果
 */
public suspend fun seedLedger(environment: SharedEnvironment, profile: SeedProfile): SeedResult =
    LedgerSeeder(environment.koin.get(), environment.koin.get(), environment.koin.get()).seed(profile)
