//
//  AlignmentWriter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData

/// 在一次寫入內讓 SwiftData 有差異的紀錄和共用資料庫相同，不含照片；由呼叫端開始寫入與存檔
struct AlignmentWriter {

    // MARK: - Properties

    /// 這次寫入的 context
    let context: ModelContext
}

// MARK: - Nested Types

private extension AlignmentWriter {

    /// 一種紀錄新增與更新之後的結果
    struct Changes {

        /// 新增的筆數
        var insertedCount = 0

        /// 共用資料庫沒有、還沒刪除的紀錄
        var surplus: [any PersistentModel] = []
    }
}

// MARK: - Internal Method

extension AlignmentWriter {

    /// 先新增與更新每一種紀錄，最後才刪除共用資料庫沒有的
    ///
    /// - Parameter plan: 要寫回的內容
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`；
    ///   新增或刪除的筆數和找出差異時不同時丟出 `.saveFailed(underlying: SharedLedgerError)`，不可以存檔
    func apply(_ plan: AlignmentPlan) throws(PersistenceError) {
        let changes = try updateLookups(to: plan) + updateCampaigns(to: plan)
            + [updateFeeItems(to: plan), updateOrders(to: plan)]
        let insertedCount = changes.reduce(0) { count, change in
            count + change.insertedCount
        }
        let surplus = changes.flatMap(\.surplus)
        guard insertedCount == plan.insertedCount, surplus.count == plan.removedCount else {
            throw .saveFailed(
                underlying: SharedLedgerError.failed(diagnosticCode: "legacyLedgerChanged")
            )
        }
        for record in surplus {
            context.delete(record)
        }
    }
}

// MARK: - Private Method

private extension AlignmentWriter {

    /// 新增與更新商品類別、付款方式、對帳狀態與訂單來源
    ///
    /// - Parameter plan: 要寫回的內容
    /// - Returns: 每一種紀錄的結果
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func updateLookups(to plan: AlignmentPlan) throws(PersistenceError) -> [Changes] {
        [
            try update(
                FetchDescriptor<CategoryRecord>(),
                to: plan.categories,
                line: { DatasetLine(category: $0.name) },
                makeRecord: { CategoryRecord(name: $0) },
                assign: { name, record in record.name = name }
            ),
            try update(
                FetchDescriptor<ReconciliationStatusRecord>(),
                to: plan.reconciliationStatuses,
                line: { DatasetLine(reconciliationStatus: $0.name) },
                makeRecord: { ReconciliationStatusRecord(name: $0) },
                assign: { name, record in record.name = name }
            ),
            try update(
                FetchDescriptor<PaymentMethodRecord>(),
                to: plan.paymentMethods,
                line: { DatasetLine(LegacyPaymentMethod($0)) },
                makeRecord: { method in
                    PaymentMethodRecord(
                        name: method.name,
                        isCardless: method.isCardless,
                        isBankTransfer: method.isBankTransfer
                    )
                },
                assign: { method, record in record.flags = method.currentFlags }
            ),
            try update(
                FetchDescriptor<OrderSourceRecord>(),
                to: plan.orderSources,
                line: { DatasetLine(LegacyOrderSource($0)) },
                makeRecord: { source in
                    let record = OrderSourceRecord(name: source.name)
                    assign(source, to: record)
                    return record
                },
                assign: { source, record in assign(source, to: record) }
            ),
        ]
    }

    /// 新增與更新費用項目
    ///
    /// - Parameter plan: 要寫回的內容
    /// - Returns: 費用項目的結果
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func updateFeeItems(to plan: AlignmentPlan) throws(PersistenceError) -> Changes {
        try update(
            FetchDescriptor<FeeItemRecord>(),
            to: plan.feeItems,
            line: { DatasetLine(LegacyFeeItem($0)) },
            makeRecord: { item in
                FeeItemRecord(
                    name: item.name,
                    calculation: item.calculation.rawValue,
                    rateBase: item.rateBase.rawValue,
                    rounding: item.rounding.rawValue,
                    defaultValue: item.defaultValue,
                    appliesToNewOrders: item.appliesToNewOrders
                )
            },
            assign: { item, record in
                record.calculation = item.calculation.rawValue
                record.rateBase = item.rateBase.rawValue
                record.rounding = item.rounding.rawValue
                record.defaultValue = item.defaultValue
                record.appliesToNewOrders = item.appliesToNewOrders
            }
        )
    }

    /// 新增與更新開團和行事曆提醒
    ///
    /// - Parameter plan: 要寫回的內容
    /// - Returns: 每一種紀錄的結果
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func updateCampaigns(to plan: AlignmentPlan) throws(PersistenceError) -> [Changes] {
        [
            try update(
                FetchDescriptor<CampaignRecord>(),
                to: plan.campaigns,
                line: { DatasetLine(LegacyCampaign($0)) },
                makeRecord: { CampaignRecord(campaign: $0) },
                assign: { campaign, record in record.apply(campaign) }
            ),
            try update(
                FetchDescriptor<CampaignReminderRecord>(),
                to: plan.reminderLinks,
                line: { DatasetLine(LegacyReminderLink($0)) },
                makeRecord: { link in
                    CampaignReminderRecord(
                        campaignID: link.campaignID,
                        eventIdentifier: link.eventIdentifier,
                        reminderTimestamp: link.reminderTimestamp
                    )
                },
                assign: { link, record in
                    // 鍵由兩個欄位接成，不同的開團與事件可能接出相同的鍵
                    record.campaignID = link.campaignID
                    record.eventIdentifier = link.eventIdentifier
                    record.reminderTimestamp = link.reminderTimestamp
                }
            ),
        ]
    }

    /// 新增與更新訂單；新增的訂單沒有照片，既有訂單的照片不變
    ///
    /// - Parameter plan: 要寫回的內容
    /// - Returns: 訂單的結果
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func updateOrders(to plan: AlignmentPlan) throws(PersistenceError) -> Changes {
        var descriptor = FetchDescriptor<OrderRecord>()
        descriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos
        return try update(
            descriptor,
            to: plan.orders,
            line: { DatasetLine(LegacyOrder($0)) },
            makeRecord: { OrderRecord(order: $0) },
            assign: { order, record in record.apply(order) }
        )
    }

    /// 新增與更新一種紀錄；同鍵的紀錄先留下內容相同的，剩下的依序改欄位，不夠的才新增
    ///
    /// - Parameters:
    ///   - descriptor: 讀出這一種紀錄的查詢
    ///   - contents: 每個有差異的鍵在共用資料庫的全部紀錄；空的時候不讀取
    ///   - line: 把紀錄轉成資料集的一行，用來取得鍵與比較內容
    ///   - makeRecord: 以共用資料庫的內容建立紀錄
    ///   - assign: 把共用資料庫的內容寫進既有的紀錄
    /// - Returns: 新增的筆數與多出來的紀錄
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func update<Record: PersistentModel, Content>(
        _ descriptor: FetchDescriptor<Record>,
        to contents: [LedgerDifference.Key: [Content]],
        line: (Record) -> DatasetLine,
        makeRecord: (Content) -> Record,
        assign: (Content, Record) -> Void
    ) throws(PersistenceError) -> Changes {
        var changes = Changes()
        guard !contents.isEmpty else {
            return changes
        }
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        let recordsByKey = Dictionary(grouping: records) { record in
            LedgerDifference.Key(line(record).key)
        }

        for key in contents.keys.sorted() {
            var remainingRecords = recordsByKey[key] ?? []
            var remainingContents: [Content] = []
            for content in contents[key] ?? [] {
                let text = line(makeRecord(content)).text
                let index = remainingRecords.firstIndex { record in
                    line(record).text.utf8.elementsEqual(text.utf8)
                }
                if let index {
                    remainingRecords.remove(at: index)
                } else {
                    remainingContents.append(content)
                }
            }
            for (content, record) in zip(remainingContents, remainingRecords) {
                assign(content, record)
            }
            for content in remainingContents.dropFirst(remainingRecords.count) {
                context.insert(makeRecord(content))
                changes.insertedCount += 1
            }
            for record in remainingRecords.dropFirst(remainingContents.count) {
                changes.surplus.append(record)
            }
        }
        return changes
    }

    /// 把訂單來源的設定寫進紀錄
    ///
    /// - Parameters:
    ///   - source: 訂單來源
    ///   - record: 要寫入的紀錄
    func assign(_ source: OrderSourceInfo, to record: OrderSourceRecord) {
        record.fees = source.fees.map { persistedFee($0) }
        record.acceptedPaymentMethods = source.acceptedPaymentMethods.map { method in
            PersistedAcceptedPaymentMethod(
                paymentMethodName: method.paymentMethodName,
                fees: method.fees.map { persistedFee($0) }
            )
        }
    }

    /// 轉換訂單來源的一筆費用
    ///
    /// - Parameter fee: 費用數值
    /// - Returns: 紀錄保存的費用數值
    func persistedFee(_ fee: FeeItemValue) -> PersistedFeeItemValue {
        PersistedFeeItemValue(feeItemName: fee.feeItemName, value: fee.value)
    }
}
