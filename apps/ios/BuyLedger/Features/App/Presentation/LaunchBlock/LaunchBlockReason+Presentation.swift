//
//  LaunchBlockReason+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Presentation Properties

extension LaunchBlockReason {

    /// 阻擋畫面的圖示
    var iconName: String {
        switch self {
        case .newerState, .sharedUnavailable(.newerSchema), .switchNotCompleted(.newerStateFile):
            "arrow.down.app"

        case .insufficientSpace, .switchNotCompleted(.insufficientSpace):
            "internaldrive"

        case .legacyStoreRetired:
            "externaldrive.badge.questionmark"

        case .stateFileUnreadable, .stateFileUnwritable, .sharedUnavailable,
             .retirementNotRecorded, .moveAsideUnfinished, .openingInterrupted,
             .legacyStoreEmpty, .switchNotCompleted:
            "externaldrive.badge.exclamationmark"
        }
    }

    /// 阻擋畫面的標題
    var title: LocalizedStringResource {
        switch self {
        case .newerState, .sharedUnavailable(.newerSchema):
            "launch.block.label.newerVersionRequired"

        case .sharedUnavailable(.unreadable):
            "launch.block.label.ledgerNotOpened"

        case .sharedUnavailable(.damaged):
            "launch.block.label.ledgerNeedsAttention"

        case .stateFileUnreadable, .stateFileUnwritable, .sharedUnavailable,
             .retirementNotRecorded:
            "common.general.label.unableOpenData"

        case .insufficientSpace:
            "launch.block.label.insufficientSpace"

        case .legacyStoreEmpty:
            "launch.block.label.noOrders"

        case .legacyStoreRetired:
            "launch.block.label.chooseStart"

        case .moveAsideUnfinished, .openingInterrupted, .switchNotCompleted:
            "launch.block.label.migrationUnfinished"
        }
    }

    /// SwiftData 訂單筆數的標籤；它等著匯入或分不出新舊時，不能說成舊資料
    var legacyOrdersTitle: LocalizedStringResource {
        switch self {
        case .legacyStoreEmpty:
            "launch.block.label.currentOrders"

        case .stateFileUnreadable, .stateFileUnwritable, .insufficientSpace,
             .moveAsideUnfinished, .openingInterrupted, .switchNotCompleted:
            "launch.block.label.deviceOrders"

        case .newerState, .sharedUnavailable, .retirementNotRecorded, .legacyStoreRetired:
            "launch.block.label.legacyOrders"
        }
    }

    /// 共用資料庫訂單筆數的標籤；說明已經講明它是最新的資料時用同一個名稱，切換沒有完成時使用者還沒看過它的資料
    var sharedOrdersTitle: LocalizedStringResource {
        switch self {
        case .switchNotCompleted:
            "launch.block.label.migratedOrders"

        case .sharedUnavailable, .retirementNotRecorded, .moveAsideUnfinished,
             .openingInterrupted:
            "launch.block.label.ledgerOrders"

        case .newerState, .stateFileUnreadable, .stateFileUnwritable, .insufficientSpace,
             .legacyStoreEmpty, .legacyStoreRetired:
            "launch.block.label.sharedOrders"
        }
    }

    /// 是否顯示資料庫的訂單筆數；只能裝較新的版本時沒有要比較的
    var showsOrderCounts: Bool {
        self != .newerState
    }
}

extension LaunchResolution {

    /// 是否以警示的樣式呈現；現在的資料之後不會出現在 App 裡
    var isDestructive: Bool {
        switch self {
        case .recoverLegacyStore, .moveSharedLedgerAside:
            true

        case .retry, .continueWithLocalData, .restoreFromSharedLedger, .startEmpty,
             .importRetiredStore:
            false
        }
    }
}
