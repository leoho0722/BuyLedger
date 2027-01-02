//
//  MigrationIssueKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 狀態頁說明得出來的遷移問題，原始字串是共用資料庫記錄的代碼
enum MigrationIssueKind: String, CaseIterable, Sendable {

    /// 訂單編號重複
    case duplicateOrderID

    /// 開團編號重複
    case duplicateCampaignID

    /// 開團名稱重複
    case duplicateCampaignName

    /// 主檔名稱重複
    case duplicateReferenceName

    /// 列舉的原始字串沒有對應的列舉值
    case unknownEnumValue

    /// 金額無法轉換
    case invalidAmount

    /// 商品數量超出範圍
    case quantityOutOfRange

    /// 主檔名稱只有大小寫不同
    case caseOnlyNameDifference

    /// 訂單使用的名稱不存在
    case missingReference

    /// 同一個開團有多筆行事曆提醒
    case multipleReminderLinks

    /// 名稱看起來相同，但使用不同的 Unicode 寫法
    case mixedUnicodeForm

    /// 匯入之後兩邊的內容不同
    case checksumMismatch

    /// 讀不出共用資料庫的內容，沒辦法比對
    case checksumUnavailable

    /// 違反資料表的限制
    case constraintViolation

    /// 欄位的值讀不懂，或超出能保存的範圍
    case invalidValue

    /// 寫不進共用資料庫
    case writeFailed

    /// 照片沒有放進照片目錄
    case photoFailed

    /// 移開的資料庫讀不出先前的遷移紀錄
    case migrationMetaLost

    /// 狀態檔不見了，由共用資料庫的紀錄重建
    case migrationStateMissing

    /// 同一次寫入在兩個資料庫的結果不同
    case shadowResultMismatch

    /// 不知道共用資料庫有沒有寫入
    case shadowResultUnknown

    /// 比對時兩個資料庫的紀錄不同
    case shadowRecordMismatch

    /// 每一筆紀錄都相同，但依幣別的金額合計不同
    case shadowTotalMismatch

    /// 資料相同，但同一次讀取的結果不同
    case shadowReadMismatch

    /// SwiftData 沒有訂單，共用資料庫卻有
    case legacyStoreEmpty

    /// 對齊時從 SwiftData 刪除了共用資料庫沒有的紀錄
    case alignmentRemoved

    /// 從 SwiftData 補回了共用資料庫遺失或毀損的照片檔
    case photoFileRestored

    /// 兩個資料庫都沒有這張照片
    case photoFileMissing

    /// App 與共用模組的公式結果不同
    case formulaMismatch

    /// 沒有改以共用資料庫為主
    case primarySwitchAborted

    /// 停止寫回時 SwiftData 可能少了最後幾筆
    case legacyStoreBehind
}

// MARK: - Computed Properties

extension MigrationIssueKind {

    /// 狀態頁顯示的問題說明
    var title: LocalizedStringResource {
        switch self {
        case .duplicateOrderID:
            "settings.migration.label.duplicateOrderID"

        case .duplicateCampaignID:
            "settings.migration.label.duplicateCampaignID"

        case .duplicateCampaignName:
            "settings.migration.label.duplicateCampaignName"

        case .duplicateReferenceName:
            "settings.migration.label.duplicateReferenceName"

        case .unknownEnumValue:
            "settings.migration.label.unknownEnumValue"

        case .invalidAmount:
            "settings.migration.label.invalidAmount"

        case .quantityOutOfRange:
            "settings.migration.label.quantityOutOfRange"

        case .caseOnlyNameDifference:
            "settings.migration.label.caseOnlyNameDifference"

        case .missingReference:
            "settings.migration.label.missingReference"

        case .multipleReminderLinks:
            "settings.migration.label.multipleReminderLinks"

        case .mixedUnicodeForm:
            "settings.migration.label.mixedUnicodeForm"

        case .checksumMismatch:
            "settings.migration.label.checksumMismatch"

        case .checksumUnavailable:
            "settings.migration.label.checksumUnavailable"

        case .constraintViolation:
            "settings.migration.label.constraintViolation"

        case .invalidValue:
            "settings.migration.label.invalidValue"

        case .writeFailed:
            "settings.migration.label.writeFailed"

        case .photoFailed:
            "settings.migration.label.photoFailed"

        case .migrationMetaLost:
            "settings.migration.label.migrationMetaLost"

        case .migrationStateMissing:
            "settings.migration.label.migrationStateMissing"

        case .shadowResultMismatch:
            "settings.migration.label.shadowResultMismatch"

        case .shadowResultUnknown:
            "settings.migration.label.shadowResultUnknown"

        case .shadowRecordMismatch:
            "settings.migration.label.shadowRecordMismatch"

        case .shadowTotalMismatch:
            "settings.migration.label.shadowTotalMismatch"

        case .shadowReadMismatch:
            "settings.migration.label.shadowReadMismatch"

        case .legacyStoreEmpty:
            "settings.migration.label.legacyStoreEmpty"

        case .alignmentRemoved:
            "settings.migration.label.alignmentRemoved"

        case .photoFileRestored:
            "settings.migration.label.photoFileRestored"

        case .photoFileMissing:
            "settings.migration.label.photoFileMissing"

        case .formulaMismatch:
            "settings.migration.label.formulaMismatch"

        case .primarySwitchAborted:
            "settings.migration.label.primarySwitchAborted"

        case .legacyStoreBehind:
            "settings.migration.label.legacyStoreBehind"
        }
    }
}

// MARK: - Internal Method

extension MigrationIssueKind {

    /// 狀態頁顯示的欄位或操作名稱
    ///
    /// - Parameter detail: 問題紀錄的補充說明
    /// - Returns: 只有名稱的文字；補充說明是 checksum、代碼或備份名稱時為空字串
    func names(in detail: String) -> String {
        switch self {
        case .unknownEnumValue, .invalidAmount, .quantityOutOfRange, .missingReference,
             .mixedUnicodeForm, .invalidValue, .shadowResultUnknown, .shadowTotalMismatch:
            detail

        case .shadowRecordMismatch:
            LedgerDifference.RecordedDetail(text: detail).names

        case .formulaMismatch:
            formulaItemNames(in: detail)

        case .shadowResultMismatch, .shadowReadMismatch:
            ReturnedContentDifference.RecordedDetail(text: detail).names

        case .duplicateOrderID, .duplicateCampaignID, .duplicateCampaignName,
             .duplicateReferenceName, .caseOnlyNameDifference, .multipleReminderLinks,
             .checksumMismatch, .checksumUnavailable, .constraintViolation, .writeFailed,
             .photoFailed, .migrationMetaLost, .migrationStateMissing, .legacyStoreEmpty,
             .alignmentRemoved, .photoFileRestored, .photoFileMissing, .primarySwitchAborted,
             .legacyStoreBehind:
            ""
        }
    }
}

// MARK: - Private Method

private extension MigrationIssueKind {

    /// 從公式不同的說明取出項目名稱，哪一邊沒有與無法計算的原因只留在紀錄裡
    ///
    /// - Parameter detail: 以 `, ` 分隔的項目，前後可能帶有原因
    /// - Returns: 項目名稱，或值讀不懂的欄位名稱；其他無法計算的原因為空字串
    func formulaItemNames(in detail: String) -> String {
        let separator = ", "
        return detail
            .split(separator: separator)
            .compactMap { formulaItemName(in: $0) }
            .joined(separator: separator)
    }

    /// 從公式不同的說明其中一項取出名稱
    ///
    /// - Parameter item: 說明以分隔拆開之後的一項
    /// - Returns: 項目或欄位的名稱，這一項只有原因時為 `nil`
    func formulaItemName(in item: Substring) -> String? {
        let fieldPrefix = "unconvertible.unreadableValue."
        if item.hasPrefix(fieldPrefix) {
            return String(item.dropFirst(fieldPrefix.count))
        }
        guard !item.hasPrefix("unconvertible."), !item.hasPrefix("sharedFailed.") else {
            return nil
        }

        for suffix in [".missingInShared", ".missingInApp"] where item.hasSuffix(suffix) {
            return String(item.dropLast(suffix.count))
        }
        return String(item)
    }
}
