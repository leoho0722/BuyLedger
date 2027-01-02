//
//  LaunchOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

/// 交給共用模組的啟動準備結果
enum LaunchOutcome: Equatable, Sendable {

    /// 還不知道能不能顯示主內容
    ///
    /// - Parameter isUpdatingData: 是否正在更新資料，要顯示準備中的畫面
    case preparing(isUpdatingData: Bool)

    /// 不能顯示主內容，由使用者決定
    ///
    /// - Parameter explanation: 要說明的事
    case needsResolution(LaunchExplanation)

    /// SwiftData 的檔案已經移到備份，重新啟動後才能使用
    case relaunchRequired

    /// 可以顯示主內容
    ///
    /// - Parameter legacyData: SwiftData 的資料有沒有匯入
    case dataAvailable(legacyData: LegacyDataState)
}

// MARK: - Computed Properties

extension LaunchOutcome {

    /// 對應的共用模組型別
    var sharedReadiness: any SharedCapabilities.LaunchReadiness {
        switch self {
        case .preparing(let isUpdatingData):
            SharedCapabilities.LaunchReadiness.Preparing(isUpdatingData: isUpdatingData)

        case .needsResolution(let explanation):
            SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: explanation.resolutions.map {
                    SharedCapabilities.LaunchResolutionOption(
                        code: $0.rawValue,
                        needsConfirmation: $0.needsConfirmation,
                        needsUnlock: explanation.needsUnlock(for: $0)
                    )
                },
                explanation: explanation.text,
                hasFailedResolution: explanation.hasFailedResolution,
                offersMigrationStatus: explanation.offersMigrationStatus,
                hidesContentWhileLocked: explanation.hidesContentWhileLocked
            )

        case .relaunchRequired:
            SharedCapabilities.LaunchReadiness.RelaunchRequired.shared

        case .dataAvailable(let legacyData):
            SharedCapabilities.LaunchReadiness.DataAvailable(legacyData: legacyData.sharedState)
        }
    }
}
