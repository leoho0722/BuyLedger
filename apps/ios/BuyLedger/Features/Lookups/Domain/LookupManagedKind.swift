//
//  LookupManagedKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

/// 共用同一個管理畫面的主檔種類，只含名稱、沒有附帶設定的主檔
///
/// - Note: 訂單來源、付款方式與費用項目附帶設定，由各自的管理畫面處理
enum LookupManagedKind: CaseIterable, Sendable {

    /// 商品類別主檔
    case category

    /// 對帳狀態主檔
    case reconciliationStatus
}

// MARK: - Computed Properties

extension LookupManagedKind {

    /// 對應的目錄種類，提供管理畫面的標題與文字
    var catalogKind: LookupCatalogKind {
        switch self {
        case .category:
            .category

        case .reconciliationStatus:
            .reconciliationStatus
        }
    }
}
