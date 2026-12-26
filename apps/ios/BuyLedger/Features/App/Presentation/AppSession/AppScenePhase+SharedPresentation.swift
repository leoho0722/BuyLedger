//
//  AppScenePhase+SharedPresentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

// MARK: - Computed Properties

extension AppScenePhase {

    /// 交給共用模組的場景階段
    var sharedScenePhase: SharedPresentation.session.SessionScenePhase {
        switch self {
        case .active:
            .ACTIVE

        case .inactive:
            .INACTIVE

        case .background:
            .BACKGROUND
        }
    }
}
