//
//  LaunchBlock+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Presentation Properties

extension LaunchBlock {

    /// 是否顯示 SwiftData 的訂單筆數；裝置上沒有資料庫，或它已經退役時不顯示
    var showsLegacyOrderCount: Bool {
        guard case .pending = legacyStore else {
            return false
        }
        return true
    }

    /// SwiftData 的訂單筆數，讀不到或不顯示時為 `nil`
    var legacyOrderCount: Int? {
        guard case .pending(let orderCount) = legacyStore else {
            return nil
        }
        return orderCount
    }
}

// MARK: - Internal Method

extension LaunchBlock {

    /// 說明之後的補充：檔案都會保留、重試以外的處理方式，或舊資料截至哪一天
    ///
    /// - Parameters:
    ///   - locale: App 語言的 `locale`
    ///   - timeZone: 判定日期所屬年月日的時區
    /// - Returns: 補充說明，沒有要補充時為 `nil`
    func hint(locale: Locale, timeZone: TimeZone) -> LocalizedStringResource? {
        switch reason {
        case .newerState, .sharedUnavailable(.notCreated), .legacyStoreEmpty:
            nil

        case .sharedUnavailable(.damaged):
            // 說明已經寫明可以改用新的帳本，檔案都會保留
            nil

        case .stateFileUnreadable, .stateFileUnwritable, .insufficientSpace,
             .retirementNotRecorded, .moveAsideUnfinished:
            "launch.block.message.filesKept"

        case .sharedUnavailable(.newerSchema):
            // 同一個版本重試不會成功，不提重試
            "launch.block.message.newerSchemaHint"

        case .sharedUnavailable:
            "launch.block.message.moveAsideKeepsFiles"

        case .openingInterrupted(let canMoveAside):
            canMoveAside
                ? "launch.block.message.openingInterruptedHint"
                : "launch.block.message.migrationDataKept"

        case .legacyStoreRetired:
            if let date = importableDate(locale: locale, timeZone: timeZone) {
                LocalizedStringResource(
                    "launch.block.message.retiredDataThrough",
                    defaultValue: "\(date)"
                )
            } else {
                "launch.block.message.retiredDataMissing"
            }

        case .switchNotCompleted:
            "launch.block.message.migrationDataKept"
        }
    }

    /// 按鈕上的動作名稱
    ///
    /// - Parameters:
    ///   - resolution: 使用者可以選擇的動作
    ///   - locale: App 語言的 `locale`
    ///   - timeZone: 判定日期所屬年月日的時區
    /// - Returns: 動作名稱；再匯入一次舊資料時寫明資料截至哪一天
    func title(
        of resolution: LaunchResolution,
        locale: Locale,
        timeZone: TimeZone
    ) -> LocalizedStringResource {
        switch resolution {
        case .retry:
            "common.action.button.retry"

        case .continueWithLocalData:
            "launch.block.button.continueWithDeviceData"

        case .moveSharedLedgerAside:
            // 另一份資料可以還原或只剩不完整的訂單時，移開的意思是不使用它
            startsNewLedger(resolution)
                ? "launch.block.button.moveAside"
                : "launch.block.button.continueEmpty"

        case .recoverLegacyStore:
            "common.general.label.continueBlankDatabase"

        case .restoreFromSharedLedger:
            "launch.block.button.restoreOrders"

        case .startEmpty:
            "launch.block.button.startEmpty"

        case .importRetiredStore:
            LocalizedStringResource(
                "launch.block.button.importRetired",
                defaultValue: "\(importableDateText(locale: locale, timeZone: timeZone))"
            )
        }
    }

    /// 確認視窗的標題；改用新的帳本時用較短的問句，其他和按鈕相同
    ///
    /// - Parameters:
    ///   - resolution: 等使用者確認的動作
    ///   - locale: App 語言的 `locale`
    ///   - timeZone: 判定日期所屬年月日的時區
    /// - Returns: 確認視窗的標題
    func confirmationTitle(
        for resolution: LaunchResolution,
        locale: Locale,
        timeZone: TimeZone
    ) -> LocalizedStringResource {
        startsNewLedger(resolution)
            ? "launch.block.label.confirmMoveAside"
            : title(of: resolution, locale: locale, timeZone: timeZone)
    }

    /// 確認視窗的執行按鈕；改用新的帳本時寫明動作，其他寫「繼續」
    ///
    /// - Parameter resolution: 等使用者確認的動作
    /// - Returns: 執行按鈕的名稱
    func confirmationActionTitle(for resolution: LaunchResolution) -> LocalizedStringResource {
        startsNewLedger(resolution)
            ? "launch.block.button.confirmMoveAside"
            : "launch.block.button.confirmContinue"
    }

    /// 繼續之前的說明：接下來會發生什麼事、哪些資料可能不會出現，以及哪些檔案會留著
    ///
    /// - Parameters:
    ///   - resolution: 等使用者確認的動作
    ///   - locale: App 語言的 `locale`
    ///   - timeZone: 判定日期所屬年月日的時區
    /// - Returns: 確認視窗的說明，不需要確認的動作為 `nil`
    func confirmationMessage(
        for resolution: LaunchResolution,
        locale: Locale,
        timeZone: TimeZone
    ) -> LocalizedStringResource? {
        switch resolution {
        case .retry, .restoreFromSharedLedger:
            nil

        case .continueWithLocalData:
            localDataMessage

        case .moveSharedLedgerAside:
            moveAsideMessage

        case .recoverLegacyStore:
            recoveryMessage

        case .startEmpty:
            "launch.block.message.confirmStartEmpty"

        case .importRetiredStore:
            LocalizedStringResource(
                "launch.block.message.confirmImportRetired",
                defaultValue: "\(importableDateText(locale: locale, timeZone: timeZone))"
            )
        }
    }
}

// MARK: - Private Properties

private extension LaunchBlock {

    /// 是否因為沒有可以匯入的訂單而停下來
    var isLegacyStoreEmpty: Bool {
        guard case .legacyStoreEmpty = reason else {
            return false
        }
        return true
    }

    /// 以這台裝置上的資料繼續之前的說明；共用資料庫的紀錄不能確定時，會匯入的 SwiftData 可能不是最新的
    var localDataMessage: LocalizedStringResource {
        guard reason != .stateFileUnreadable(canRebuildFromLedger: true) else {
            return "launch.block.message.confirmRecordedData"
        }
        return legacyStore == .missing
            ? "launch.block.message.confirmDeviceData"
            : "launch.block.message.confirmLegacyData"
    }

    /// 移開 SwiftData 之前的說明；寫不出備份時內容還讀得到，先建議清出空間再試
    var recoveryMessage: LocalizedStringResource {
        reason == .switchNotCompleted(.backupFailed)
            ? "launch.block.message.confirmReplaceBeforeBackup"
            : "launch.block.message.confirmReplaceUnreadable"
    }

    /// 移開共用資料庫之前的說明，寫明檔案會保留、哪些訂單不會出現，以及接下來怎麼開始
    var moveAsideMessage: LocalizedStringResource {
        switch legacyStore {
        case .retired(_, isStored: true):
            "launch.block.message.confirmMoveAsideThenChoose"

        case .pending where isLegacyStoreEmpty:
            "launch.block.message.confirmEmpty"

        case .missing, .pending(orderCount: 0), .retired(_, isStored: false):
            "launch.block.message.confirmMoveAsideThenEmpty"

        case .pending:
            "launch.block.message.confirmMoveAsideThenImport"
        }
    }
}

// MARK: - Private Method

private extension LaunchBlock {

    /// 動作是不是以「改用新的帳本」呈現；沒有訂單可以匯入時，同一個動作呈現為不還原
    ///
    /// - Parameter resolution: 使用者可以選擇的動作
    /// - Returns: 以「改用新的帳本」呈現時為 `true`
    func startsNewLedger(_ resolution: LaunchResolution) -> Bool {
        resolution == .moveSharedLedgerAside && !isLegacyStoreEmpty
    }

    /// 可以再匯入一次的舊資料截至哪一天
    ///
    /// - Parameters:
    ///   - locale: App 語言的 `locale`
    ///   - timeZone: 判定日期所屬年月日的時區
    /// - Returns: 西曆的年月日，沒有可以匯入的舊資料時為 `nil`
    func importableDate(locale: Locale, timeZone: TimeZone) -> String? {
        guard case .retired(let dataThrough, isStored: true) = legacyStore else {
            return nil
        }
        return dataThrough.date.formatted(.gregorianLongDate(timeZone: timeZone, locale: locale))
    }

    /// 可以再匯入一次的舊資料截至哪一天，沒有時顯示「—」
    ///
    /// - Parameters:
    ///   - locale: App 語言的 `locale`
    ///   - timeZone: 判定日期所屬年月日的時區
    /// - Returns: 顯示在按鈕與確認視窗的日期
    func importableDateText(locale: Locale, timeZone: TimeZone) -> String {
        importableDate(locale: locale, timeZone: timeZone) ?? "—"
    }
}
