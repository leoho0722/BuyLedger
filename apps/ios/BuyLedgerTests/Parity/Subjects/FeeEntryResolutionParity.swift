//
//  FeeEntryResolutionParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

@testable import BuyLedger

/// 訂單編輯與報價的費用帶入規則：新訂單、選訂單來源、選付款方式與加入費用項目
struct FeeEntryResolutionParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "fee-entry-resolution"
}

// MARK: - Nested Types

extension FeeEntryResolutionParity {

    /// 使用者的操作
    enum Action: String, Codable {

        /// 加入一個費用項目
        case addFeeItem

        /// 建立新訂單
        case newOrder

        /// 選擇訂單來源
        case selectOrderSource

        /// 選擇付款方式
        case selectPaymentMethod
    }

    /// 案例輸入
    struct Input: Codable {

        /// 使用者的操作
        var action: Action

        /// 選擇或加入的名稱；建立新訂單時為空字串
        var target = ""

        /// 操作前的費用清單
        var entries: [ParityFeeEntry] = []

        /// 操作前的訂單來源
        var orderSource = ""

        /// 操作前的付款方式
        var paymentMethod = ""

        /// 費用項目主檔
        var feeItems: [FeeItem]

        /// 訂單來源主檔
        var orderSources: [OrderSource]
    }

    /// 費用項目主檔的一筆
    struct FeeItem: Codable {

        /// 名稱
        var name: String

        /// 計算方式
        var calculation = FeeCalculation.rate

        /// 比例基準
        var rateBase = FeeRateBase.chargedAmount

        /// 尾數處理方式
        var rounding = FeeRounding.unrounded

        /// 預設值
        var defaultValue: CanonicalDecimal

        /// 是否套用於新訂單
        var appliesToNewOrders = false
    }

    /// 訂單來源或付款方式組合設定的費用
    struct FeeValue: Codable {

        /// 費用項目名稱
        var feeItemName: String

        /// 數值
        var value: CanonicalDecimal
    }

    /// 訂單來源接受的付款方式
    struct AcceptedMethod: Codable {

        /// 付款方式名稱
        var paymentMethodName: String

        /// 組合設定的費用
        var fees: [FeeValue]
    }

    /// 訂單來源主檔的一筆
    struct OrderSource: Codable {

        /// 名稱
        var name: String

        /// 來源設定的費用
        var fees: [FeeValue]

        /// 接受的付款方式
        var acceptedPaymentMethods: [AcceptedMethod]
    }

    /// 案例結果
    struct Expected: Codable {

        /// 操作後的訂單來源接受的付款方式，依名稱排序
        var acceptedPaymentMethodNames: [String]

        /// 操作後還能加入的費用項目，依名稱排序
        var addableFeeItemNames: [String]

        /// 操作後的費用清單
        var entries: [ParityFeeEntry]

        /// 操作後的付款方式
        var paymentMethod: String
    }
}

// MARK: - ParitySubjectProtocol

extension FeeEntryResolutionParity: ParitySubjectProtocol {

    /// 帶入、取代、保留與找不到主檔的案例
    var cases: [ParityCase<Input>] {
        [
            makeCase("new order takes default fees by name", .newOrder),
            makeCase(
                "source fees replace an entry in place",
                .selectOrderSource,
                target: "Mall",
                entries: [
                    ParityFeeEntry(name: "Fee 2", calculation: .fixedAmount, value: 15),
                    ParityFeeEntry(name: "Fee 10", value: "0.01"),
                ]
            ),
            makeCase(
                "accepted payment method is kept with new fees",
                .selectOrderSource,
                target: "Direct",
                entries: mallEntries,
                orderSource: "Mall",
                paymentMethod: "Method 2"
            ),
            makeCase(
                "payment method not accepted is cleared",
                .selectOrderSource,
                target: "Direct",
                entries: mallEntries,
                orderSource: "Mall",
                paymentMethod: "Method 10"
            ),
            makeCase(
                "unknown order source removes source fees",
                .selectOrderSource,
                target: "Missing",
                entries: mallEntries,
                orderSource: "Mall",
                paymentMethod: "Method 10"
            ),
            makeCase(
                "payment method fees skip items missing from the catalog",
                .selectPaymentMethod,
                target: "Method 10",
                entries: [ParityFeeEntry(name: "Fee 10", value: "0.01")],
                orderSource: "Mall"
            ),
            makeCase(
                "switching payment method removes its fees",
                .selectPaymentMethod,
                target: "Method 2",
                entries: mallEntries,
                orderSource: "Mall",
                paymentMethod: "Method 10"
            ),
            makeCase(
                "added fee item goes last",
                .addFeeItem,
                target: "Card fee",
                entries: [ParityFeeEntry(name: "Platform fee", value: "0.05")],
                orderSource: "Direct",
                paymentMethod: "Method 2"
            ),
            makeCase(
                "adding a fee item already listed changes nothing",
                .addFeeItem,
                target: "Fee 10",
                entries: mallEntries,
                orderSource: "Mall",
                paymentMethod: "Method 10"
            ),
        ]
    }

    /// 執行操作並列出操作後可以選的付款方式與費用項目
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 操作後的結果
    func evaluate(_ input: Input) -> Expected {
        let feeItems = input.feeItems.map {
            FeeItemInfo(
                name: $0.name,
                calculation: $0.calculation,
                rateBase: $0.rateBase,
                rounding: $0.rounding,
                defaultValue: $0.defaultValue.value,
                appliesToNewOrders: $0.appliesToNewOrders
            )
        }
        let orderSources = input.orderSources.map { source in
            OrderSourceInfo(
                name: source.name,
                fees: feeItemValues(source.fees),
                acceptedPaymentMethods: source.acceptedPaymentMethods.map {
                    AcceptedPaymentMethod(
                        paymentMethodName: $0.paymentMethodName,
                        fees: feeItemValues($0.fees)
                    )
                }
            )
        }
        let (resolution, orderSource) = resolve(
            input,
            feeItems: feeItems,
            orderSources: orderSources
        )
        return Expected(
            acceptedPaymentMethodNames: OrderFeeEntryResolver.acceptedPaymentMethodNames(
                of: orderSource,
                orderSources: orderSources
            ),
            addableFeeItemNames: OrderFeeEntryResolver
                .addableFeeItems(feeItems: feeItems, entries: resolution.entries)
                .map(\.name),
            entries: resolution.entries.map(ParityFeeEntry.init),
            paymentMethod: resolution.paymentMethod
        )
    }
}

// MARK: - Private Method

private extension FeeEntryResolutionParity {

    /// 案例共用的費用項目主檔，兩個項目套用於新訂單
    var feeItems: [FeeItem] {
        [
            FeeItem(name: "Fee 10", defaultValue: "0.01", appliesToNewOrders: true),
            FeeItem(
                name: "Fee 2",
                calculation: .fixedAmount,
                rounding: .roundUp,
                defaultValue: 15,
                appliesToNewOrders: true
            ),
            FeeItem(
                name: "Card fee",
                rateBase: .foreignCardPayment,
                rounding: .roundHalfUp,
                defaultValue: "0.015"
            ),
            FeeItem(name: "Platform fee", rounding: .roundDown, defaultValue: "0.05"),
        ]
    }

    /// 案例共用的訂單來源主檔，`Mall` 的組合含一個主檔沒有的費用
    var orderSources: [OrderSource] {
        [
            OrderSource(
                name: "Mall",
                fees: [
                    FeeValue(feeItemName: "Platform fee", value: "0.06"),
                    FeeValue(feeItemName: "Fee 2", value: 20),
                ],
                acceptedPaymentMethods: [
                    AcceptedMethod(
                        paymentMethodName: "Method 10",
                        fees: [
                            FeeValue(feeItemName: "Card fee", value: "0.02"),
                            FeeValue(feeItemName: "Removed fee", value: "0.5"),
                        ]
                    ),
                    AcceptedMethod(paymentMethodName: "Method 2", fees: []),
                ]
            ),
            OrderSource(
                name: "Direct",
                fees: [],
                acceptedPaymentMethods: [
                    AcceptedMethod(
                        paymentMethodName: "Method 2",
                        fees: [FeeValue(feeItemName: "Card fee", value: "0.03")]
                    ),
                ]
            ),
        ]
    }

    /// 已選 `Mall` 與 `Method 10` 的費用清單，另有一筆使用者自己加的費用
    var mallEntries: [ParityFeeEntry] {
        [
            ParityFeeEntry(name: "Fee 10", value: "0.01"),
            ParityFeeEntry(
                name: "Fee 2",
                calculation: .fixedAmount,
                rounding: .roundUp,
                value: 20,
                origin: .orderSource
            ),
            ParityFeeEntry(
                name: "Platform fee",
                rounding: .roundDown,
                value: "0.06",
                origin: .orderSource
            ),
            ParityFeeEntry(
                name: "Card fee",
                rateBase: .foreignCardPayment,
                rounding: .roundHalfUp,
                value: "0.02",
                origin: .paymentMethod
            ),
        ]
    }

    /// 建立使用共用主檔的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - action: 使用者的操作
    ///   - target: 選擇或加入的名稱
    ///   - entries: 操作前的費用清單
    ///   - orderSource: 操作前的訂單來源
    ///   - paymentMethod: 操作前的付款方式
    /// - Returns: 案例
    func makeCase(
        _ name: String,
        _ action: Action,
        target: String = "",
        entries: [ParityFeeEntry] = [],
        orderSource: String = "",
        paymentMethod: String = ""
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                action: action,
                target: target,
                entries: entries,
                orderSource: orderSource,
                paymentMethod: paymentMethod,
                feeItems: feeItems,
                orderSources: orderSources
            )
        )
    }

    /// 還原費用設定
    ///
    /// - Parameter fees: 對照檔內的費用設定
    /// - Returns: 公式使用的費用設定
    func feeItemValues(_ fees: [FeeValue]) -> [FeeItemValue] {
        fees.map { FeeItemValue(feeItemName: $0.feeItemName, value: $0.value.value) }
    }

    /// 執行操作，算出操作後的費用清單、訂單來源與付款方式
    ///
    /// - Parameters:
    ///   - input: 案例輸入
    ///   - feeItems: 費用項目主檔
    ///   - orderSources: 訂單來源主檔
    /// - Returns: 操作後的費用清單與付款方式，以及操作後的訂單來源
    func resolve(
        _ input: Input,
        feeItems: [FeeItemInfo],
        orderSources: [OrderSourceInfo]
    ) -> (resolution: OrderFeeEntryResolution, orderSource: String) {
        let entries = input.entries.map(\.orderFeeEntry)
        let resolvedEntries: [OrderFeeEntry]
        switch input.action {
        case .addFeeItem:
            resolvedEntries = OrderFeeEntryResolver.addingFeeItem(
                named: input.target,
                to: entries,
                feeItems: feeItems
            )

        case .newOrder:
            resolvedEntries = OrderFeeEntryResolver.newOrderEntries(feeItems: feeItems)

        case .selectOrderSource:
            let resolution = OrderFeeEntryResolver.selectingOrderSource(
                input.target,
                entries: entries,
                paymentMethod: input.paymentMethod,
                feeItems: feeItems,
                orderSources: orderSources
            )
            return (resolution, input.target)

        case .selectPaymentMethod:
            let resolution = OrderFeeEntryResolution(
                entries: OrderFeeEntryResolver.selectingPaymentMethod(
                    input.target,
                    entries: entries,
                    orderSource: input.orderSource,
                    feeItems: feeItems,
                    orderSources: orderSources
                ),
                paymentMethod: input.target
            )
            return (resolution, input.orderSource)
        }
        let resolution = OrderFeeEntryResolution(
            entries: resolvedEntries,
            paymentMethod: input.paymentMethod
        )
        return (resolution, input.orderSource)
    }
}
