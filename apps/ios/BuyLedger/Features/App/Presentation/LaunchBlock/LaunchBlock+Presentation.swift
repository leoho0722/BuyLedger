//
//  LaunchBlock+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Presentation Properties

extension LaunchBlock {

    /// 說明之後的補充：檔案都會保留，或重試以外的處理方式；沒有要補充時為 `nil`
    var hint: LocalizedStringResource? {
        guard !isLegacyStoreAvailable else {
            return reason.hint
        }
        if reason == .stateFileUnavailable {
            // 還沒開啟共用資料庫，不能說兩份都打不開
            return "launch.block.message.oneCopyUnavailable"
        }
        return resolutions.contains(.recoverLegacyStore)
            ? "launch.block.message.bothUnavailable"
            : reason.hint
    }
}
