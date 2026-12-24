//
//  PrimaryStoreStatus+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Computed Properties

extension PrimaryStoreStatus {

    /// 狀態頁顯示能不能換回前一個版本
    var rollbackTitle: LocalizedStringResource {
        isRollbackAvailable
            ? "settings.migration.label.rollbackAvailable"
            : "settings.migration.label.rollbackUnavailable"
    }
}

extension PrimaryStoreStatus.WriteBack {

    /// 狀態頁顯示的寫回狀況
    var title: LocalizedStringResource {
        switch self {
        case .active:
            "settings.migration.label.writeBackActive"

        case .stopped:
            "settings.migration.label.writeBackStopped"

        case .unavailable:
            "settings.migration.label.writeBackUnavailable"
        }
    }
}

// MARK: - Internal Method

extension PrimaryStoreStatus {

    /// 狀態頁說明換回前一個版本的條件與限制
    ///
    /// - Parameter hasMissingPhotos: 是否有訂單的照片在兩個資料庫都找不到
    /// - Returns: 換回前一個版本的說明
    func rollbackMessage(hasMissingPhotos: Bool) -> LocalizedStringResource {
        guard isRollbackAvailable else {
            return "settings.migration.message.rollbackUnavailable"
        }
        return hasMissingPhotos
            ? "settings.migration.message.rollbackAsksAboutPhotos"
            : "settings.migration.message.rollbackAvailable"
    }
}
