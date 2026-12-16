//
//  LedgerOrder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

/// 一筆代購訂單，記錄客戶、商品項目、各項成本與收款狀態；訂單的讀寫與總覽、分析、客戶的彙總都以它為單位
struct LedgerOrder: Codable, Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 單筆訂單可附加的照片張數上限
    static let maxPhotoCount = 5

    /// 訂單編號
    let id: String

    /// 客戶資料
    let customer: LedgerCustomer

    /// 訂單目前狀態
    let status: OrderStatus

    /// 商品幣別
    let currency: CurrencyCode

    /// 訂單日期
    let date: Date

    /// 商品項目
    let items: [LedgerOrderItem]

    /// 商品成本 (TWD)
    let itemCost: Decimal

    /// 國內運費成本 (TWD)
    let domesticShipping: Decimal

    /// 國際運費成本 (TWD)
    let internationalShipping: Decimal

    /// 商品來源國的國內運費成本 (TWD)
    let foreignDomesticShipping: Decimal

    /// 刷卡手續費比例
    let cardFeeRate: Decimal

    /// 平台手續費比例
    let platformFeeRate: Decimal

    /// 金流手續費比例
    let paymentFeeRate: Decimal

    /// 向客戶收取的金額 (TWD)
    let chargedAmount: Decimal

    /// 無卡付款的折抵金額 (TWD)
    let cardlessDeductionAmount: Decimal

    /// 無卡付款的補款金額 (TWD)
    let cardlessSupplementAmount: Decimal

    /// 訂單來源
    let orderSource: String

    /// 商品類別
    let categories: [String]

    /// 付款方式
    let paymentMethod: String

    /// 訂單備註；沒有備註時為空字串
    let notes: String

    /// 對帳狀態；不需對帳時為空字串
    let reconciliationStatus: String

    /// 所屬開團名稱；空陣列表示散單
    let campaignNames: [String]

    /// 收款狀態
    let paymentReceiptStatus: PaymentReceiptStatus

    /// 是否為貨到付款
    let isCashOnDelivery: Bool

    /// 訂單照片；沒有照片時為空陣列
    let photos: [Data]

    /// 合併前的訂單編號；非合併訂單為空陣列
    let mergedSourceIDs: [String]

    /// 費用快照，每筆為帶入當下的完整設定；沒有費用時為空陣列
    var feeEntries: [OrderFeeEntry] = []
}

// MARK: - Computed Properties

extension LedgerOrder {

    /// 訂單的財務摘要
    var summary: OrderSummary {
        OrderSummary(order: self)
    }

    /// 這筆訂單是否由多筆訂單合併而成 (合併後產生的新訂單)
    var isMergeResult: Bool {
        !mergedSourceIDs.isEmpty
    }

    /// 是否計入「類別收益」彙總
    var isCountedInCategoryBreakdown: Bool {
        !isMergeResult && (OrderStatus.realizedStatuses.contains(status) || status == .merged)
    }

    /// 費用計算用的基準金額：國外刷卡支付金額為商品成本加來源國當地運費，收款金額取實際收款
    var feeBaseAmounts: FeeBaseAmounts {
        FeeBaseAmounts(
            itemCost: itemCost,
            foreignDomesticShipping: foreignDomesticShipping,
            chargedAmount: chargedAmount
        )
    }

    /// 列表中的商品摘要，每項商品一行
    var itemSummary: String {
        guard !items.isEmpty else {
            return "未命名商品"
        }

        return items.map { "\($0.name) x\($0.quantity)" }.joined(separator: "\n")
    }

    /// 顯示用的訂單編號短碼
    var displayID: String {
        let maxDisplayLength = 15
        guard id.count > maxDisplayLength else {
            return id
        }
        return String(id.prefix(maxDisplayLength))
    }
}

// MARK: - Internal Method

extension LedgerOrder {

    /// 篩出總覽本月損益、分析走勢與成本結構、客戶累計消費共用的營收歸屬訂單
    ///
    /// - Parameter orders: 要篩選的訂單
    /// - Returns: 排除合併來源後的已實現訂單
    static func revenueAttributionOrders(from orders: [LedgerOrder]) -> [LedgerOrder] {
        let mergedSourceIDs = Set(orders.flatMap(\.mergedSourceIDs))
        return orders.filter {
            OrderStatus.realizedStatuses.contains($0.status) && !mergedSourceIDs.contains($0.id)
        }
    }

    /// 依付款方式主檔旗標正規化訂單上會影響損益的欄位
    ///
    /// - Parameter flags: 付款方式分類旗標
    /// - Returns: 套用旗標後的訂單
    func applyingPaymentMethodFlags(_ flags: PaymentMethodFlags) -> LedgerOrder {
        let normalizedChargedAmount = max(0, chargedAmount)
        let normalizedDeduction = flags.isCardless
            ? min(normalizedChargedAmount, max(0, cardlessDeductionAmount))
            : 0
        let normalizedSupplement = flags.isCardless
            ? max(0, cardlessSupplementAmount)
            : 0
        let normalizedReconciliationStatus = (flags.isCardless || flags.isBankTransfer)
            ? reconciliationStatus.trimmingCharacters(in: .whitespacesAndNewlines)
            : ""

        return rebuilt(
            cardlessDeductionAmount: normalizedDeduction,
            cardlessSupplementAmount: normalizedSupplement,
            reconciliationStatus: normalizedReconciliationStatus,
            isCashOnDelivery: flags.isCashOnDelivery
        )
    }

    /// 只替換訂單引用的付款方式名稱，保留其餘欄位
    ///
    /// - Parameter name: 新付款方式名稱
    /// - Returns: 改名後的訂單
    func renamingPaymentMethod(to name: String) -> LedgerOrder {
        rebuilt(paymentMethod: name)
    }

    /// 只替換訂單引用的訂單來源，保留其餘欄位
    ///
    /// - Parameter name: 新訂單來源名稱
    /// - Returns: 改名後的訂單
    func renamingOrderSource(to name: String) -> LedgerOrder {
        rebuilt(orderSource: name)
    }

    /// 替換訂單中的指定類別
    ///
    /// - Parameters:
    ///   - oldName: 舊類別名稱
    ///   - newName: 新類別名稱
    /// - Returns: 改名後的訂單
    func renamingCategory(from oldName: String, to newName: String) -> LedgerOrder {
        rebuilt(categories: categories.map { $0 == oldName ? newName : $0 })
    }

    /// 只替換訂單引用的對帳狀態，保留其餘欄位
    ///
    /// - Parameter name: 新對帳狀態名稱
    /// - Returns: 改名後的訂單
    func renamingReconciliationStatus(to name: String) -> LedgerOrder {
        rebuilt(reconciliationStatus: name)
    }

    /// 替換訂單中的指定開團名稱
    ///
    /// - Parameters:
    ///   - oldName: 舊開團名稱
    ///   - newName: 新開團名稱
    /// - Returns: 改名後的訂單
    func renamingCampaign(from oldName: String, to newName: String) -> LedgerOrder {
        rebuilt(campaignNames: campaignNames.map { $0 == oldName ? newName : $0 })
    }

    /// 移除訂單中的指定開團名稱
    ///
    /// - Parameter name: 要移除的開團名稱
    /// - Returns: 移除後的訂單
    func removingCampaign(_ name: String) -> LedgerOrder {
        rebuilt(campaignNames: campaignNames.filter { $0 != name })
    }

    /// 替換費用清單中的指定費用名稱，改名後若已有同名費用則合併，結果留在保留費用的位置
    ///
    /// - Parameters:
    ///   - oldName: 舊的費用名稱
    ///   - newName: 新的費用名稱
    /// - Returns: 改名並合併後的訂單，費用清單沒有舊名稱時為原訂單
    func renamingFeeItem(from oldName: String, to newName: String) -> LedgerOrder {
        guard let renamedIndex = feeEntries.firstIndex(where: { $0.name == oldName }) else {
            return self
        }
        let original = feeEntries[renamedIndex]
        let renamedEntry = OrderFeeEntry(
            name: newName,
            calculation: original.calculation,
            rateBase: original.rateBase,
            rounding: original.rounding,
            value: original.value,
            origin: original.origin
        )
        let keptIndex = feeEntries.indices.first {
            $0 != renamedIndex && feeEntries[$0].name == newName
        }
        var entries = feeEntries
        if let keptIndex {
            let kept = feeEntries[keptIndex]
            entries[keptIndex] = kept.combined(with: renamedEntry, on: feeBaseAmounts)
            entries.remove(at: renamedIndex)
        } else {
            entries[renamedIndex] = renamedEntry
        }
        return rebuilt(feeEntries: entries)
    }

    /// 依合併規則整合這筆 (主訂單) 與副訂單，產生合併後的新訂單
    ///
    /// - Parameters:
    ///   - secondary: 副訂單 (使用者選定的那筆)
    ///   - now: 合併當下時間；呼叫端應從 `@Dependency(\.date)` 取得
    ///   - isCardless: 由付款方式旗標判定是否為無卡付款
    /// - Returns: 合併後的訂單；客戶、訂單狀態、幣別、訂單來源與收款狀態沿用主訂單
    /// - Note: 編號在儲存時才產生，空字串表示尚未指派
    func merged(
        with secondary: LedgerOrder,
        now: Date,
        isCardless: (String) -> Bool
    ) -> LedgerOrder {
        /// 依客戶實付計算加權平均比例；分母為 0 時沿用主訂單
        ///
        /// - Parameters:
        ///   - primaryRate: 主訂單比例
        ///   - secondaryRate: 副訂單比例
        /// - Returns: 合併後比例
        func weightedRate(_ primaryRate: Decimal, _ secondaryRate: Decimal) -> Decimal {
            let totalCharged = chargedAmount + secondary.chargedAmount
            guard totalCharged > 0 else {
                return primaryRate
            }

            let weightedTotal = primaryRate * chargedAmount
                + secondaryRate * secondary.chargedAmount
            let weighted = weightedTotal / totalCharged
            return max(0, min(1, weighted))
        }

        let paymentSource: LedgerOrder
        if paymentMethod == secondary.paymentMethod {
            paymentSource = self
        } else if isCardless(secondary.paymentMethod), !isCardless(paymentMethod) {
            // 任一方為無卡付款時，以無卡規則計算
            paymentSource = secondary
        } else {
            paymentSource = self
        }

        var seenCategoryNames = Set<String>()
        let mergedCategories = (categories + secondary.categories).filter {
            seenCategoryNames.insert($0).inserted
        }
        var seenCampaignNames = Set<String>()
        let mergedCampaignNames = (campaignNames + secondary.campaignNames).filter {
            seenCampaignNames.insert($0).inserted
        }

        // 合併兩筆備註時，以獨立一行的多個 dash 連接非空內容
        let trimmedPrimary = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSecondary = secondary.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let mergedNotes: String
        switch (trimmedPrimary.isEmpty, trimmedSecondary.isEmpty) {
        case (false, false):
            let notesSeparator = "----------"
            mergedNotes = "\(trimmedPrimary)\n\(notesSeparator)\n\(trimmedSecondary)"

        case (false, true):
            mergedNotes = trimmedPrimary

        case (true, false):
            mergedNotes = trimmedSecondary

        case (true, true):
            mergedNotes = ""
        }

        return rebuilt(
            id: "",
            date: now,
            items: items + secondary.items,
            itemCost: itemCost + secondary.itemCost,
            domesticShipping: domesticShipping + secondary.domesticShipping,
            internationalShipping: internationalShipping + secondary.internationalShipping,
            foreignDomesticShipping: foreignDomesticShipping + secondary.foreignDomesticShipping,
            cardFeeRate: weightedRate(cardFeeRate, secondary.cardFeeRate),
            platformFeeRate: weightedRate(platformFeeRate, secondary.platformFeeRate),
            paymentFeeRate: weightedRate(paymentFeeRate, secondary.paymentFeeRate),
            chargedAmount: chargedAmount + secondary.chargedAmount,
            cardlessDeductionAmount: cardlessDeductionAmount + secondary.cardlessDeductionAmount,
            cardlessSupplementAmount: cardlessSupplementAmount + secondary.cardlessSupplementAmount,
            categories: mergedCategories,
            paymentMethod: paymentSource.paymentMethod,
            notes: mergedNotes,
            reconciliationStatus: paymentSource.reconciliationStatus,
            campaignNames: mergedCampaignNames,
            isCashOnDelivery: false,
            photos: photos + secondary.photos,
            mergedSourceIDs: [id, secondary.id],
            feeEntries: mergedFeeEntries(with: secondary)
        )
    }

    /// 複製訂單並覆寫指定欄位，未指定 (`nil`) 的欄位沿用原值
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - customer: 客戶資料
    ///   - status: 訂單目前狀態
    ///   - currency: 商品幣別
    ///   - date: 訂單日期
    ///   - items: 商品項目
    ///   - itemCost: 商品成本 (TWD)
    ///   - domesticShipping: 國內運費成本 (TWD)
    ///   - internationalShipping: 國際運費成本 (TWD)
    ///   - foreignDomesticShipping: 商品來源國的國內運費成本 (TWD)
    ///   - cardFeeRate: 刷卡手續費比例
    ///   - platformFeeRate: 平台手續費比例
    ///   - paymentFeeRate: 金流手續費比例
    ///   - chargedAmount: 向客戶收取的金額 (TWD)
    ///   - cardlessDeductionAmount: 無卡付款的折抵金額 (TWD)
    ///   - cardlessSupplementAmount: 無卡付款的補款金額 (TWD)
    ///   - orderSource: 訂單來源
    ///   - categories: 商品類別
    ///   - paymentMethod: 付款方式
    ///   - notes: 訂單備註
    ///   - reconciliationStatus: 對帳狀態
    ///   - campaignNames: 所屬開團名稱
    ///   - paymentReceiptStatus: 收款狀態
    ///   - isCashOnDelivery: 是否為貨到付款
    ///   - photos: 訂單照片
    ///   - mergedSourceIDs: 合併前的訂單編號
    ///   - feeEntries: 費用快照
    /// - Returns: 覆寫後的新訂單
    /// - Note: 新增 stored property 時須同步補參數，漏補會讓帶預設值的新欄位靜默被清空
    func rebuilt(
        id: String? = nil,
        customer: LedgerCustomer? = nil,
        status: OrderStatus? = nil,
        currency: CurrencyCode? = nil,
        date: Date? = nil,
        items: [LedgerOrderItem]? = nil,
        itemCost: Decimal? = nil,
        domesticShipping: Decimal? = nil,
        internationalShipping: Decimal? = nil,
        foreignDomesticShipping: Decimal? = nil,
        cardFeeRate: Decimal? = nil,
        platformFeeRate: Decimal? = nil,
        paymentFeeRate: Decimal? = nil,
        chargedAmount: Decimal? = nil,
        cardlessDeductionAmount: Decimal? = nil,
        cardlessSupplementAmount: Decimal? = nil,
        orderSource: String? = nil,
        categories: [String]? = nil,
        paymentMethod: String? = nil,
        notes: String? = nil,
        reconciliationStatus: String? = nil,
        campaignNames: [String]? = nil,
        paymentReceiptStatus: PaymentReceiptStatus? = nil,
        isCashOnDelivery: Bool? = nil,
        photos: [Data]? = nil,
        mergedSourceIDs: [String]? = nil,
        feeEntries: [OrderFeeEntry]? = nil
    ) -> LedgerOrder {
        LedgerOrder(
            id: id ?? self.id,
            customer: customer ?? self.customer,
            status: status ?? self.status,
            currency: currency ?? self.currency,
            date: date ?? self.date,
            items: items ?? self.items,
            itemCost: itemCost ?? self.itemCost,
            domesticShipping: domesticShipping ?? self.domesticShipping,
            internationalShipping: internationalShipping ?? self.internationalShipping,
            foreignDomesticShipping: foreignDomesticShipping ?? self.foreignDomesticShipping,
            cardFeeRate: cardFeeRate ?? self.cardFeeRate,
            platformFeeRate: platformFeeRate ?? self.platformFeeRate,
            paymentFeeRate: paymentFeeRate ?? self.paymentFeeRate,
            chargedAmount: chargedAmount ?? self.chargedAmount,
            cardlessDeductionAmount: cardlessDeductionAmount ?? self.cardlessDeductionAmount,
            cardlessSupplementAmount: cardlessSupplementAmount ?? self.cardlessSupplementAmount,
            orderSource: orderSource ?? self.orderSource,
            categories: categories ?? self.categories,
            paymentMethod: paymentMethod ?? self.paymentMethod,
            notes: notes ?? self.notes,
            reconciliationStatus: reconciliationStatus ?? self.reconciliationStatus,
            campaignNames: campaignNames ?? self.campaignNames,
            paymentReceiptStatus: paymentReceiptStatus ?? self.paymentReceiptStatus,
            isCashOnDelivery: isCashOnDelivery ?? self.isCashOnDelivery,
            photos: photos ?? self.photos,
            mergedSourceIDs: mergedSourceIDs ?? self.mergedSourceIDs,
            feeEntries: feeEntries ?? self.feeEntries
        )
    }
}

// MARK: - Private Method

private extension LedgerOrder {

    /// 依名稱對齊主副訂單的費用，主訂單的費用依原順序在前，其後接副訂單獨有的費用
    ///
    /// - Parameter secondary: 副訂單
    /// - Returns: 合併後的費用清單，兩邊都沒有費用時為空陣列
    func mergedFeeEntries(with secondary: LedgerOrder) -> [OrderFeeEntry] {
        var result: [OrderFeeEntry] = []
        for entry in feeEntries {
            let counterpart = secondary.feeEntries.first { $0.name == entry.name }
            let mergedEntry = mergedFeeEntry(
                entry,
                counterpart: counterpart,
                entryBases: feeBaseAmounts,
                counterpartBases: secondary.feeBaseAmounts
            )
            result.append(mergedEntry)
        }

        let primaryNames = Set(feeEntries.map(\.name))
        for entry in secondary.feeEntries where !primaryNames.contains(entry.name) {
            let mergedEntry = mergedFeeEntry(
                entry,
                counterpart: nil,
                entryBases: secondary.feeBaseAmounts,
                counterpartBases: feeBaseAmounts
            )
            result.append(mergedEntry)
        }
        return result
    }

    /// 合併一筆費用與另一張訂單的同名費用，兩者的算法、比例基準或尾數處理不同時改成不處理尾數的固定金額，否則合併數值
    ///
    /// - Parameters:
    ///   - entry: 主訂單的費用，主訂單沒有時為副訂單的費用
    ///   - counterpart: 另一張訂單的同名費用，沒有時為 `nil`
    ///   - entryBases: `entry` 所屬訂單的基準金額
    ///   - counterpartBases: 另一張訂單的基準金額
    /// - Returns: 合併後的費用，算法、比例基準、尾數處理與來源取自 `entry`
    func mergedFeeEntry(
        _ entry: OrderFeeEntry,
        counterpart: OrderFeeEntry?,
        entryBases: FeeBaseAmounts,
        counterpartBases: FeeBaseAmounts
    ) -> OrderFeeEntry {
        if let counterpart {
            let isSameRule = counterpart.calculation == entry.calculation
                && counterpart.rateBase == entry.rateBase
                && counterpart.rounding == entry.rounding
            guard isSameRule else {
                return entry.combinedAsFixedAmount(
                    keptAmount: entry.amount(on: entryBases),
                    mergedAmount: counterpart.amount(on: counterpartBases)
                )
            }
        }
        let value = mergedValue(
            entry,
            counterpart: counterpart,
            entryBases: entryBases,
            counterpartBases: counterpartBases
        )
        return entry.replacingValue(with: value)
    }

    /// 合併後的數值；固定金額直接相加，比例依兩張訂單各自的基準金額加權平均並限制在 0 至 1
    ///
    /// - Parameters:
    ///   - entry: 主訂單的費用，主訂單沒有時為副訂單的費用
    ///   - counterpart: 另一張訂單的同名費用，沒有時數值當 0 計算
    ///   - entryBases: `entry` 所屬訂單的基準金額
    ///   - counterpartBases: 另一張訂單的基準金額
    /// - Returns: 合併後的數值；兩邊基準金額都是 0 時沿用 `entry` 的數值
    func mergedValue(
        _ entry: OrderFeeEntry,
        counterpart: OrderFeeEntry?,
        entryBases: FeeBaseAmounts,
        counterpartBases: FeeBaseAmounts
    ) -> Decimal {
        let counterpartValue = counterpart?.value ?? 0
        guard entry.calculation == .rate else {
            return entry.value + counterpartValue
        }
        let entryWeight = entryBases.amount(for: entry.rateBase)
        let counterpartWeight = counterpartBases.amount(for: entry.rateBase)
        let totalWeight = entryWeight + counterpartWeight
        guard totalWeight > 0 else {
            return entry.value
        }
        let weightedTotal = entry.value * entryWeight + counterpartValue * counterpartWeight
        return entry.replacingValue(with: weightedTotal / totalWeight).clampedToValidRange().value
    }
}
