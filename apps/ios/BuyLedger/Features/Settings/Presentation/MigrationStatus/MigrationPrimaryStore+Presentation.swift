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

// MARK: - Internal Method

extension MigrationPrimaryStore {

    /// 狀態頁說明資料遷移會做什麼
    ///
    /// - Parameter isDualSaving: 每次儲存是否也寫入另一個資料庫
    /// - Returns: 說明；切換之後沒有寫回時，不能說隨時可以換回前一個版本
    func purposeMessage(isDualSaving: Bool) -> LocalizedStringResource {
        switch self {
        case .swiftData:
            "settings.migration.message.purpose"

        case .shared where isDualSaving:
            "settings.migration.message.purposeAfterSwitch"

        case .shared:
            "settings.migration.message.purposeWithoutWriteBack"
        }
    }
}
