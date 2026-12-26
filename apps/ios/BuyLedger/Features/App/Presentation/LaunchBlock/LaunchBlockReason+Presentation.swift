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
        case .newerState, .sharedUnavailable(.newerSchema):
            "arrow.down.app"

        case .insufficientSpace:
            "internaldrive"

        case .landingFailed(.photosMissing, _):
            "photo.badge.exclamationmark"

        case .stateFileUnavailable, .sharedUnavailable, .landingFailed, .legacyStoreEmpty:
            "externaldrive.badge.exclamationmark"
        }
    }

    /// 阻擋畫面的標題
    var title: LocalizedStringResource {
        switch self {
        case .newerState, .sharedUnavailable(.newerSchema):
            "launch.block.label.newerVersionRequired"

        case .stateFileUnavailable, .sharedUnavailable:
            "common.general.label.unableOpenData"

        case .insufficientSpace:
            "launch.block.label.insufficientSpace"

        case .landingFailed(.photosMissing, _):
            "launch.block.label.photosMissing"

        case .landingFailed:
            "launch.block.label.updateUnfinished"

        case .legacyStoreEmpty:
            "launch.block.label.noOrders"
        }
    }

    /// SwiftData 訂單筆數的標籤；它是主要來源、已經更新或分不出新舊時，不能說成舊資料
    var legacyOrdersTitle: LocalizedStringResource {
        switch self {
        case .legacyStoreEmpty:
            "launch.block.label.currentOrders"

        case .stateFileUnavailable, .insufficientSpace, .landingFailed(.photosMissing, _):
            "launch.block.label.deviceOrders"

        case .newerState, .sharedUnavailable, .landingFailed:
            "launch.block.label.legacyOrders"
        }
    }

    /// SwiftData 正常開啟時的補充說明；畫面使用 `LaunchBlock` 的 `hint`
    var hint: LocalizedStringResource? {
        switch self {
        case .newerState, .stateFileUnavailable, .insufficientSpace, .legacyStoreEmpty:
            nil

        case .sharedUnavailable:
            "launch.block.message.filesKept"

        case .landingFailed:
            "launch.block.message.newerVersionHint"
        }
    }

    /// 是否顯示兩個資料庫的訂單筆數；只能裝較新的版本時沒有要比較的
    var showsOrderCounts: Bool {
        self != .newerState
    }

    /// 找不到照片的訂單編號，依編號排序
    var orderIDsMissingPhotos: [String] {
        guard case .landingFailed(.photosMissing(let orderIDs), _) = self else {
            return []
        }
        return orderIDs
    }

    /// 繼續之前的說明：哪些資料可能不會出現，哪些檔案會留著
    var confirmationMessage: LocalizedStringResource {
        switch self {
        case .landingFailed(.photosMissing, _):
            "launch.block.message.confirmWithoutPhotos"

        case .landingFailed:
            "launch.block.message.confirmPartlyUpdated"

        case .stateFileUnavailable:
            "launch.block.message.confirmDeviceData"

        case .newerState, .insufficientSpace, .sharedUnavailable:
            "launch.block.message.confirmLegacyData"

        case .legacyStoreEmpty:
            "launch.block.message.confirmEmpty"
        }
    }

    /// 確認視窗上執行動作的按鈕名稱
    var confirmationButtonTitle: LocalizedStringResource {
        switch self {
        case .legacyStoreEmpty:
            "launch.block.button.eraseAndContinue"

        case .newerState, .stateFileUnavailable, .insufficientSpace, .sharedUnavailable,
             .landingFailed:
            "launch.block.button.confirmContinue"
        }
    }

    /// 說明發生了什麼事
    ///
    /// - Parameter locale: App 語言的 `locale`，用來格式化容量
    /// - Returns: 阻擋畫面的說明
    func message(locale: Locale) -> LocalizedStringResource {
        switch self {
        case .newerState:
            "launch.block.message.newerState"

        case .stateFileUnavailable:
            "launch.block.message.stateFileUnavailable"

        case .insufficientSpace(let byteCount):
            LocalizedStringResource(
                "launch.block.message.insufficientSpace",
                defaultValue: "\(byteCount.formatted(.byteCount(style: .file).locale(locale)))"
            )

        case .sharedUnavailable(let cause):
            cause.message

        case .landingFailed(let failure, _):
            failure.message

        case .legacyStoreEmpty(let canRestore):
            canRestore
                ? "launch.block.message.emptyWithRestorableOrders"
                : "launch.block.message.emptyWithIncompleteOrders"
        }
    }

    /// 按鈕與確認視窗上的動作名稱
    ///
    /// - Parameter resolution: 使用者可以選擇的動作
    /// - Returns: 這個原因下的動作名稱
    func title(of resolution: LaunchResolution) -> LocalizedStringResource {
        switch (resolution, self) {
        case (.retry, _):
            "common.action.button.retry"

        case (.continueWithLegacyStore, .landingFailed(.photosMissing, _)):
            // 其他資料都已經更新，不能說成舊資料
            "launch.block.button.continueWithoutPhotos"

        case (.continueWithLegacyStore, .stateFileUnavailable):
            // 分不出哪一份資料是最新的，不能說成舊資料
            "launch.block.button.continueWithDeviceData"

        case (.continueWithLegacyStore, _):
            "launch.block.button.continueWithLegacyData"

        case (.recoverLegacyStore, _):
            "common.general.label.continueBlankDatabase"

        case (.restoreFromSharedStore, _):
            "launch.block.button.restoreOrders"

        case (.continueEmpty, _):
            "launch.block.button.continueEmpty"
        }
    }
}

// MARK: - Private Properties

private extension SharedUnavailableCause {

    /// 不能使用共用資料庫的說明
    var message: LocalizedStringResource {
        switch self {
        case .fileMissing:
            "launch.block.message.sharedFileMissing"

        case .newerSchema:
            "launch.block.message.sharedNewerSchema"

        case .unreadable:
            "launch.block.message.sharedUnreadable"

        case .damaged:
            "launch.block.message.sharedDamaged"

        case .importNotCompleted:
            "launch.block.message.sharedImportNotCompleted"

        case .ordersMissing:
            "launch.block.message.sharedOrdersMissing"

        case .repeatedInterruptions:
            "launch.block.message.sharedRepeatedInterruptions"
        }
    }
}

private extension LandingFailure {

    /// 資料沒有更新完成的說明
    var message: LocalizedStringResource {
        switch self {
        case .interrupted:
            "launch.block.message.updateInterrupted"

        case .notEqual:
            "launch.block.message.updateNotEqual"

        case .photosMissing:
            "launch.block.message.photosMissing"

        case .failed:
            "launch.block.message.updateFailed"
        }
    }
}
