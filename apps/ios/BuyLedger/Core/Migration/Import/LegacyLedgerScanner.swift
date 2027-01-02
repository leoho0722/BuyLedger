//
//  LegacyLedgerScanner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 匯入前掃描帳本快照，找出要中止匯入或要記錄的問題
struct LegacyLedgerScanner {

    // MARK: - Properties

    /// 要掃描的內容；主檔要依名稱排序，問題裡的位置才和匯入的順序相同
    let snapshot: LegacyLedgerSnapshot
}

// MARK: - Internal Method

extension LegacyLedgerScanner {

    /// 掃描整份快照
    ///
    /// - Returns: 發現的問題，相同的只列一次
    func findings() -> [LegacyLedgerFinding] {
        let allFindings = [
            referenceNameFindings(),
            orderSourceFindings(),
            feeItemFindings(),
            campaignFindings(),
            reminderFindings(),
            orderIdentityFindings(),
            orderValueFindings(),
        ].flatMap { $0 }
        var reported: Set<LegacyLedgerFinding> = []
        return allFindings.filter { reported.insert($0).inserted }
    }
}

// MARK: - Private Method

private extension LegacyLedgerScanner {

    /// 檢查五種主檔的名稱
    ///
    /// - Returns: 發現的問題
    func referenceNameFindings() -> [LegacyLedgerFinding] {
        let namesByEntity: KeyValuePairs<DatasetEntity, [String]> = [
            .category: snapshot.categories,
            .paymentMethod: snapshot.paymentMethods.map(\.name),
            .orderSource: snapshot.orderSources.map(\.name),
            .reconciliationStatus: snapshot.reconciliationStatuses,
            .feeItem: snapshot.feeItems.map(\.name),
        ]
        return namesByEntity.flatMap { entity, names in
            let records = names.enumerated().map { index, name in
                LegacyNameScanner.Record(name: name, reference: position(at: index))
            }
            let scanner = LegacyNameScanner(entity: entity, field: "name", records: records)
            return scanner.duplicates(code: .duplicateReferenceName)
                + scanner.caseOnlyDifferences()
                + scanner.mixedForms()
        }
    }

    /// 檢查訂單來源的費用金額，以及使用到的名稱的寫法
    ///
    /// - Returns: 發現的問題
    func orderSourceFindings() -> [LegacyLedgerFinding] {
        let feeItems = LegacyRecordScanner.KnownNames(snapshot.feeItems.map(\.name))
        let paymentMethods = LegacyRecordScanner.KnownNames(snapshot.paymentMethods.map(\.name))
        return snapshot.orderSources.enumerated().flatMap { index, source in
            var record = LegacyRecordScanner(
                entity: .orderSource,
                reference: position(at: index)
            )
            for fee in source.fees {
                record.check(formOf: fee.feeItemName, in: feeItems, field: "fees.feeItemName")
                record.check(amount: fee.value, field: "fees.value")
            }
            for method in source.acceptedPaymentMethods {
                record.check(
                    formOf: method.paymentMethodName,
                    in: paymentMethods,
                    field: "acceptedPaymentMethods.paymentMethodName"
                )
                for fee in method.fees {
                    record.check(
                        formOf: fee.feeItemName,
                        in: feeItems,
                        field: "acceptedPaymentMethods.fees.feeItemName"
                    )
                    record.check(amount: fee.value, field: "acceptedPaymentMethods.fees.value")
                }
            }
            return record.findings
        }
    }

    /// 檢查費用項目的列舉與預設值
    ///
    /// - Returns: 發現的問題
    func feeItemFindings() -> [LegacyLedgerFinding] {
        snapshot.feeItems.enumerated().flatMap { index, item in
            var record = LegacyRecordScanner(entity: .feeItem, reference: position(at: index))
            record.check(item.calculation, as: FeeCalculation.self, field: "calculation")
            record.check(item.rateBase, as: FeeRateBase.self, field: "rateBase")
            record.check(item.rounding, as: FeeRounding.self, field: "rounding")
            record.check(amount: item.defaultValue, field: "defaultValue")
            return record.findings
        }
    }

    /// 檢查開團的編號、名稱與狀態
    ///
    /// - Returns: 發現的問題
    func campaignFindings() -> [LegacyLedgerFinding] {
        let names = LegacyNameScanner(
            entity: .campaign,
            field: "name",
            records: snapshot.campaigns.map { campaign in
                LegacyNameScanner.Record(name: campaign.name, reference: campaign.id)
            }
        )
        let repeatedIDs = repeatedKeys(snapshot.campaigns.map(\.id)).map { id in
            LegacyLedgerFinding(code: .duplicateCampaignID, entity: .campaign, reference: id)
        }
        let unknownStatuses = snapshot.campaigns.flatMap { campaign in
            var record = LegacyRecordScanner(entity: .campaign, reference: campaign.id)
            record.check(campaign.statusRaw, as: CampaignStatus.self, field: "status")
            return record.findings
        }
        return repeatedIDs
            + names.duplicates(code: .duplicateCampaignName)
            + names.mixedForms()
            + unknownStatuses
    }

    /// 找出有多筆行事曆提醒的開團
    ///
    /// - Returns: 發現的問題，以開團編號指出
    func reminderFindings() -> [LegacyLedgerFinding] {
        repeatedKeys(snapshot.reminderLinks.map(\.campaignID)).map { campaignID in
            LegacyLedgerFinding(
                code: .multipleReminderLinks,
                entity: .campaignReminderLink,
                reference: campaignID
            )
        }
    }

    /// 檢查訂單編號與客戶名稱
    ///
    /// - Returns: 發現的問題
    func orderIdentityFindings() -> [LegacyLedgerFinding] {
        let customerNames = LegacyNameScanner(
            entity: .order,
            field: "customerName",
            records: snapshot.orders.map { order in
                LegacyNameScanner.Record(name: order.customer.name, reference: order.id)
            }
        )
        let repeatedIDs = repeatedKeys(snapshot.orders.map(\.id)).map { id in
            LegacyLedgerFinding(code: .duplicateOrderID, entity: .order, reference: id)
        }
        return repeatedIDs + customerNames.mixedForms()
    }

    /// 檢查每一筆訂單的列舉、金額、數量與使用到的名稱
    ///
    /// - Returns: 發現的問題
    func orderValueFindings() -> [LegacyLedgerFinding] {
        let categories = LegacyRecordScanner.KnownNames(snapshot.categories)
        let feeItems = LegacyRecordScanner.KnownNames(snapshot.feeItems.map(\.name))
        let paymentMethods = LegacyRecordScanner.KnownNames(snapshot.paymentMethods.map(\.name))
        let orderSources = LegacyRecordScanner.KnownNames(snapshot.orderSources.map(\.name))
        let statuses = LegacyRecordScanner.KnownNames(snapshot.reconciliationStatuses)
        let campaigns = LegacyRecordScanner.KnownNames(snapshot.campaigns.map(\.name))
        return snapshot.orders.flatMap { order in
            var record = LegacyRecordScanner(entity: .order, reference: order.id)
            checkValues(of: order, with: &record)
            record.check(name: order.orderSource, in: orderSources, field: "orderSource")
            record.check(name: order.paymentMethod, in: paymentMethods, field: "paymentMethod")
            record.check(
                name: order.reconciliationStatus,
                in: statuses,
                field: "reconciliationStatus"
            )
            for category in order.categories {
                record.check(name: category, in: categories, field: "categories")
            }
            for campaign in order.campaignNames {
                record.check(name: campaign, in: campaigns, field: "campaignNames")
            }
            for entry in order.feeEntries {
                record.check(formOf: entry.name, in: feeItems, field: "feeEntries.name")
            }
            return record.findings
        }
    }

    /// 檢查一筆訂單的列舉、金額與數量
    ///
    /// - Parameters:
    ///   - order: 訂單
    ///   - record: 收集這一筆訂單的問題
    func checkValues(of order: LegacyOrder, with record: inout LegacyRecordScanner) {
        record.check(
            order.paymentReceiptStatus,
            as: PaymentReceiptStatus.self,
            field: "paymentReceiptStatus"
        )
        let amounts: KeyValuePairs<String, Decimal> = [
            "itemCost": order.itemCost,
            "domesticShipping": order.domesticShipping,
            "internationalShipping": order.internationalShipping,
            "foreignDomesticShipping": order.foreignDomesticShipping,
            "chargedAmount": order.chargedAmount,
            "cardlessDeductionAmount": order.cardlessDeductionAmount,
            "cardlessSupplementAmount": order.cardlessSupplementAmount,
        ]
        for (field, amount) in amounts {
            record.check(amount: amount, field: field)
        }
        for item in order.items {
            record.check(amount: item.unitPrice, field: "items.unitPrice")
            record.check(quantity: item.quantity, field: "items.quantity")
        }
        for entry in order.feeEntries {
            record.check(
                entry.calculation,
                as: FeeCalculation.self,
                field: "feeEntries.calculation"
            )
            record.check(entry.rateBase, as: FeeRateBase.self, field: "feeEntries.rateBase")
            record.check(entry.rounding, as: FeeRounding.self, field: "feeEntries.rounding")
            record.check(entry.origin, as: FeeEntryOrigin.self, field: "feeEntries.origin")
            record.check(amount: entry.value, field: "feeEntries.value")
        }
    }

    /// 問題裡指出一筆主檔的寫法，名稱不可以寫出
    ///
    /// - Parameter index: 在同一種主檔裡的索引
    /// - Returns: 從 1 開始的位置
    func position(at index: Int) -> String {
        "#\(index + 1)"
    }

    /// 找出出現不只一次的編號，以位元組比較
    ///
    /// - Parameter keys: 每一筆紀錄的編號
    /// - Returns: 重複的編號，每個只列一次，維持原本的順序
    func repeatedKeys(_ keys: [String]) -> [String] {
        var counts: [[UInt8]: Int] = [:]
        return keys.filter { key in
            counts[Array(key.utf8), default: 0] += 1
            return counts[Array(key.utf8)] == 2
        }
    }
}
