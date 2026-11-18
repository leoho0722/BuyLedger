//
//  LookupManagedKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

/// 共用管理畫面管理的主檔種類，已有自己管理畫面的種類 (訂單來源、付款方式) 建不出這個型別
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

    /// 對應的訂單引用種類，寫入與改名都以它指定主檔
    var lookupKind: LookupKind {
        switch self {
        case .category:
            .category

        case .reconciliationStatus:
            .reconciliationStatus
        }
    }
}
