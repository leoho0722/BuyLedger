//
//  LaunchDecision.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 啟動判斷的結果，由 `LaunchDecider` 依目前的條件決定
enum LaunchDecision: Equatable, Sendable {

    /// 先做這一步，再重新判斷
    ///
    /// - Parameter step: 要做的步驟
    case perform(LaunchStep)

    /// 以共用資料庫顯示主內容
    case enter

    /// 顯示阻擋畫面
    ///
    /// - Parameter reason: 不能顯示主內容的原因
    case block(LaunchBlockReason)

    /// SwiftData 打不開，還不能切換，要先復原它的檔案
    case requireLegacyStoreRecovery
}
