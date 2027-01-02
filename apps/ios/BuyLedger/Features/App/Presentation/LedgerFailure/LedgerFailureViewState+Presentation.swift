//
//  LedgerFailureViewState+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation

// MARK: - Computed Properties

extension LedgerFailureViewState {

    /// 上一次選的處置沒有執行或沒有做完的說明；沒有時，或正在執行時為 `nil`
    ///
    /// 移開還沒做完時，重新開啟 App 會接著移開，按重試則會取消移開，所以要說明兩者的差別
    var failureMessage: LocalizedStringResource? {
        guard !isResolving else {
            return nil
        }

        if hasFailedUnlock {
            return isScreenLockMissing
                ? "settings.preference.message.screenLockRequired"
                : "settings.preference.message.authenticationNotCompleted"
        }

        guard hasFailedResolution else {
            return nil
        }

        guard hasUnfinishedMove else {
            return "launch.block.message.actionUnfinished"
        }

        return actions.contains(.retry)
            ? "launch.block.message.moveUnfinishedRetry"
            : "launch.block.message.moveUnfinished"
    }

    /// 確認視窗的標題；帳本不見時沒有檔案會移開，所以只說明會建立空白帳本
    var confirmationTitle: LocalizedStringResource {
        reason == .missing
            ? "launch.block.label.confirmStartEmptyLedger"
            : "launch.block.label.confirmMoveAside"
    }

    /// 確認視窗的說明
    var confirmationMessage: LocalizedStringResource {
        reason == .missing
            ? "launch.block.message.confirmStartEmptyLedger"
            : "launch.block.message.confirmMoveAsideThenEmpty"
    }

    /// 確認視窗執行按鈕的文字
    var confirmationActionTitle: LocalizedStringResource {
        reason == .missing
            ? "launch.block.button.startEmpty"
            : "launch.block.button.confirmMoveAside"
    }
}

extension LedgerFailureViewState.Reason {

    /// 圖示
    var iconName: String {
        switch self {
        case .newerSchema:
            "arrow.down.app"

        case .missing:
            "externaldrive.badge.questionmark"

        case .unreadable, .damaged, .openingInterrupted, .notUpgraded, .notCreated:
            "externaldrive.badge.exclamationmark"
        }
    }

    /// 標題
    var title: LocalizedStringResource {
        switch self {
        case .unreadable: "launch.block.label.ledgerNotOpened"
        case .newerSchema: "launch.block.label.newerVersionRequired"
        case .damaged: "launch.block.label.ledgerNeedsAttention"
        case .openingInterrupted: "launch.block.label.openingInterrupted"
        case .notUpgraded: "launch.block.label.ledgerNotUpdated"
        case .missing: "launch.block.label.ledgerMissing"
        case .notCreated: "launch.block.label.ledgerNotCreated"
        }
    }

    /// 發生了什麼事
    var message: LocalizedStringResource {
        switch self {
        case .unreadable: "launch.block.message.sharedUnreadable"
        case .newerSchema: "launch.block.message.newerState"
        case .damaged: "launch.block.message.sharedDamaged"
        case .openingInterrupted: "launch.block.message.ledgerOpeningInterrupted"
        case .notUpgraded: "launch.block.message.ledgerNotUpdated"
        case .missing: "launch.block.message.ledgerMissing"
        case .notCreated: "launch.block.message.ledgerNotCreated"
        }
    }
}
