//
//  LegacyLedgerFinding.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 匯入前掃描到的一個問題，不含姓名、備註、金額與主檔名稱
struct LegacyLedgerFinding: Hashable, Sendable {

    // MARK: - Properties

    /// 問題的種類
    let code: Code

    /// 有問題的紀錄種類
    let entity: DatasetEntity

    /// 有問題的紀錄：訂單與開團是編號，主檔是 `#<依名稱排序的位置>` (從 1 開始)，多筆以 `, ` 連接
    let reference: String

    /// 有問題的欄位，和特定欄位無關時是空字串
    var field = ""
}

// MARK: - Nested Types

extension LegacyLedgerFinding {

    /// 問題的種類
    enum Code: String, CaseIterable, Sendable {

        /// 訂單編號重複
        case duplicateOrderID

        /// 開團編號重複
        case duplicateCampaignID

        /// 編號不同的開團有相同的名稱
        case duplicateCampaignName

        /// 主檔有完全相同的名稱
        case duplicateReferenceName

        /// 列舉的原始字串沒有對應的列舉值
        case unknownEnumValue

        /// 金額無法寫成正規化十進位字串
        case invalidAmount

        /// 商品數量超出 32 位元整數的範圍
        case quantityOutOfRange

        /// 主檔名稱只有大小寫不同
        case caseOnlyNameDifference

        /// 訂單使用的主檔或開團名稱不存在
        case missingReference

        /// 同一個開團有多筆行事曆提醒
        case multipleReminderLinks

        /// 名稱看起來相同，但使用不同的 Unicode 寫法
        case mixedUnicodeForm
    }
}

// MARK: - Computed Properties

extension LegacyLedgerFinding.Code {

    /// 發現這種問題時是否中止匯入
    var abortsImport: Bool {
        switch self {
        case .duplicateOrderID, .duplicateCampaignID, .duplicateCampaignName,
                .duplicateReferenceName, .unknownEnumValue, .invalidAmount, .quantityOutOfRange:
            true

        case .caseOnlyNameDifference, .missingReference, .multipleReminderLinks, .mixedUnicodeForm:
            false
        }
    }
}
