//
//  MigrationPrimaryStore+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Computed Properties

extension MigrationPrimaryStore {

    /// 狀態頁顯示的資料庫名稱
    var title: LocalizedStringResource {
        switch self {
        case .swiftData:
            "settings.migration.label.originalDatabase"

        case .shared:
            "settings.migration.label.sharedDatabase"
        }
    }

    /// 狀態頁說明資料遷移會做什麼
    var purposeMessage: LocalizedStringResource {
        switch self {
        case .swiftData:
            "settings.migration.message.purpose"

        case .shared:
            "settings.migration.message.purposeAfterSwitch"
        }
    }

    /// 狀態頁說明雙重儲存與比對之後的處理
    var dualSavingMessage: LocalizedStringResource {
        switch self {
        case .swiftData:
            "settings.migration.message.dualSaving"

        case .shared:
            "settings.migration.message.dualSavingAfterSwitch"
        }
    }
}
