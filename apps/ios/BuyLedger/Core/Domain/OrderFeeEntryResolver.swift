//
//  OrderFeeEntryResolver.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單費用的帶入規則，依新訂單、選訂單來源與選付款方式三種情境計算費用清單，也提供付款方式與其他成本的選項
enum OrderFeeEntryResolver {

}

// MARK: - Internal Method

extension OrderFeeEntryResolver {

    /// 產生新訂單的初始費用，每個套用於新訂單的費用項目各一筆，數值取預設值、來源為其他，並依名稱排序
    ///
    /// - Parameter feeItems: 費用項目主檔
    /// - Returns: 新訂單的費用清單
    static func newOrderEntries(feeItems: [FeeItemInfo]) -> [OrderFeeEntry] {
        feeItems
            .filter(\.appliesToNewOrders)
            .sorted { lhs, rhs in
                LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
            }
            .map { OrderFeeEntry(feeItem: $0, value: $0.defaultValue, origin: .other) }
    }

    /// 計算選擇訂單來源後的費用與付款方式，移除來源的費用並帶入新來源的費用，付款方式仍被接受時保留
    ///
    /// - Parameters:
    ///   - orderSourceName: 選擇的訂單來源名稱
    ///   - entries: 目前的費用清單
    ///   - paymentMethod: 目前的付款方式名稱
    ///   - feeItems: 費用項目主檔
    ///   - orderSources: 訂單來源主檔
    /// - Returns: 帶入後的費用清單與付款方式
    static func selectingOrderSource(
        _ orderSourceName: String,
        entries: [OrderFeeEntry],
        paymentMethod: String,
        feeItems: [FeeItemInfo],
        orderSources: [OrderSourceInfo]
    ) -> OrderFeeEntryResolution {
        let source = orderSources.first { $0.name == orderSourceName }
        let withSourceFees = applying(
            source?.fees ?? [],
            origin: .orderSource,
            to: entries.filter { $0.origin != .orderSource },
            feeItems: feeItems
        )
        let keptEntries = withSourceFees.filter { $0.origin != .paymentMethod }
        let combination = source?.acceptedPaymentMethods
            .first { $0.paymentMethodName == paymentMethod }
        guard !paymentMethod.isEmpty, let combination else {
            return OrderFeeEntryResolution(entries: keptEntries, paymentMethod: "")
        }
        return OrderFeeEntryResolution(
            entries: applying(
                combination.fees,
                origin: .paymentMethod,
                to: keptEntries,
                feeItems: feeItems
            ),
            paymentMethod: paymentMethod
        )
    }

    /// 計算選擇付款方式後的費用，移除舊付款方式的費用並帶入目前訂單來源與該付款方式組合的費用
    ///
    /// - Parameters:
    ///   - paymentMethodName: 選擇的付款方式名稱
    ///   - entries: 目前的費用清單
    ///   - orderSource: 目前的訂單來源名稱
    ///   - feeItems: 費用項目主檔
    ///   - orderSources: 訂單來源主檔
    /// - Returns: 帶入後的費用清單
    static func selectingPaymentMethod(
        _ paymentMethodName: String,
        entries: [OrderFeeEntry],
        orderSource: String,
        feeItems: [FeeItemInfo],
        orderSources: [OrderSourceInfo]
    ) -> [OrderFeeEntry] {
        let source = orderSources.first { $0.name == orderSource }
        let combination = source?.acceptedPaymentMethods
            .first { $0.paymentMethodName == paymentMethodName }
        return applying(
            combination?.fees ?? [],
            origin: .paymentMethod,
            to: entries.filter { $0.origin != .paymentMethod },
            feeItems: feeItems
        )
    }

    /// 列出訂單來源接受的付款方式名稱，依名稱自然排序，給付款方式選擇器使用
    ///
    /// - Parameters:
    ///   - orderSource: 訂單來源名稱
    ///   - orderSources: 訂單來源主檔
    /// - Returns: 該來源接受的付款方式名稱；來源為空或不在主檔時為空陣列
    static func acceptedPaymentMethodNames(
        of orderSource: String,
        orderSources: [OrderSourceInfo]
    ) -> [String] {
        let source = orderSources.first { $0.name == orderSource }
        return (source?.acceptedPaymentMethods ?? [])
            .map(\.paymentMethodName)
            .sorted(by: LookupNameOrdering.areInIncreasingOrder)
    }

    /// 加入主檔中尚未在費用清單的費用項目，數值取預設值、來源為其他，接在清單最後
    ///
    /// - Parameters:
    ///   - name: 要加入的費用項目名稱
    ///   - entries: 目前的費用清單
    ///   - feeItems: 費用項目主檔
    /// - Returns: 加入後的費用清單；名稱已在清單或主檔找不到時原樣回傳
    static func addingFeeItem(
        named name: String,
        to entries: [OrderFeeEntry],
        feeItems: [FeeItemInfo]
    ) -> [OrderFeeEntry] {
        let candidates = addableFeeItems(feeItems: feeItems, entries: entries)
        guard let feeItem = candidates.first(where: { $0.name == name }) else {
            return entries
        }
        let entry = OrderFeeEntry(feeItem: feeItem, value: feeItem.defaultValue, origin: .other)
        return entries + [entry]
    }

    /// 列出主檔中尚未加入費用清單的費用項目，依名稱排序，給訂單編輯與報價的「其他成本」挑選
    ///
    /// - Parameters:
    ///   - feeItems: 費用項目主檔
    ///   - entries: 目前的費用清單
    /// - Returns: 名稱不在費用清單內的費用項目
    static func addableFeeItems(
        feeItems: [FeeItemInfo],
        entries: [OrderFeeEntry]
    ) -> [FeeItemInfo] {
        let existingNames = Set(entries.map(\.name))
        return feeItems
            .filter { !existingNames.contains($0.name) }
            .sorted { lhs, rhs in
                LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
            }
    }
}

// MARK: - Private Method

private extension OrderFeeEntryResolver {

    /// 依序帶入一組費用設定，每筆都套用同一套帶入規則
    ///
    /// - Parameters:
    ///   - fees: 費用設定，依設定的順序帶入
    ///   - origin: 帶入的來源
    ///   - entries: 目前的費用清單
    ///   - feeItems: 費用項目主檔
    /// - Returns: 帶入後的費用清單
    static func applying(
        _ fees: [FeeItemValue],
        origin: FeeEntryOrigin,
        to entries: [OrderFeeEntry],
        feeItems: [FeeItemInfo]
    ) -> [OrderFeeEntry] {
        var result = entries
        for fee in fees {
            result = bringingIn(
                fee,
                origin: origin,
                into: result,
                feeItems: feeItems
            )
        }
        return result
    }

    /// 帶入一筆費用設定，算法、基準與尾數處理取自費用項目，數值取自設定；同名費用就地取代，否則接在最後，主檔已刪除則略過
    ///
    /// - Parameters:
    ///   - fee: 費用設定
    ///   - origin: 帶入的來源
    ///   - currentEntries: 目前的費用清單
    ///   - feeItems: 費用項目主檔
    /// - Returns: 帶入後的費用清單
    static func bringingIn(
        _ fee: FeeItemValue,
        origin: FeeEntryOrigin,
        into currentEntries: [OrderFeeEntry],
        feeItems: [FeeItemInfo]
    ) -> [OrderFeeEntry] {
        guard let feeItem = feeItems.first(where: { $0.name == fee.feeItemName }) else {
            return currentEntries
        }
        let entry = OrderFeeEntry(feeItem: feeItem, value: fee.value, origin: origin)
        var result = currentEntries
        if let index = result.firstIndex(where: { $0.name == fee.feeItemName }) {
            result[index] = entry
        } else {
            result.append(entry)
        }
        return result
    }
}
