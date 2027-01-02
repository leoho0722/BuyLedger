//
//  OrderMutationParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 訂單的值變換：合併、覆寫欄位、各種改名、移除開團與套用付款方式旗標
struct OrderMutationParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "order-mutation"
}

// MARK: - Nested Types

extension OrderMutationParity {

    /// 對訂單執行的操作
    enum Action: String, Codable {

        /// 套用付款方式旗標
        case applyPaymentMethodFlags

        /// 合併主訂單與副訂單
        case merge

        /// 只覆寫指定欄位，其餘沿用
        case rebuild

        /// 移除開團名稱
        case removeCampaign

        /// 替換開團名稱
        case renameCampaign

        /// 替換商品類別
        case renameCategory

        /// 替換費用名稱，改名後撞到同名費用時合併
        case renameFeeItem

        /// 替換訂單來源
        case renameOrderSource

        /// 替換付款方式
        case renamePaymentMethod

        /// 替換對帳狀態
        case renameReconciliationStatus
    }

    /// 案例輸入；每個操作只用到自己需要的欄位，其餘為缺值
    struct Input: Codable {

        /// 對訂單執行的操作
        var action: Action

        /// 操作前的訂單；合併時是主訂單
        var order: ParityOrder

        /// 併入的副訂單；只有合併使用
        @ExplicitNull var secondaryOrder: ParityOrder? = nil

        /// 合併當下的時間；只有合併使用
        @ExplicitNull var nowEpochMillis: EpochMilliseconds? = nil

        /// 屬於無卡付款的付款方式名稱；只有合併使用
        @ExplicitNull var cardlessPaymentMethods: [String]? = nil

        /// 要覆寫的欄位；只有覆寫欄位使用
        @ExplicitNull var rebuild: Rebuild? = nil

        /// 付款方式旗標；只有套用旗標使用
        @ExplicitNull var paymentMethodFlags: PaymentMethodFlags? = nil

        /// 改名後的名稱，或要移除的開團名稱；替換付款方式、訂單來源、對帳狀態與移除開團使用
        @ExplicitNull var name: String? = nil

        /// 舊名稱；替換商品類別、開團與費用名稱使用
        @ExplicitNull var oldName: String? = nil

        /// 新名稱；替換商品類別、開團與費用名稱使用
        @ExplicitNull var newName: String? = nil
    }

    /// 覆寫欄位的設定，缺值的欄位沿用原訂單
    struct Rebuild: Codable {

        /// 訂單編號
        @ExplicitNull var id: String? = nil

        /// 訂單狀態
        @ExplicitNull var status: OrderStatus? = nil

        /// 向客戶收取的金額
        @ExplicitNull var chargedAmount: CanonicalDecimal? = nil

        /// 收款狀態
        @ExplicitNull var paymentReceiptStatus: PaymentReceiptStatus? = nil
    }

    /// 案例結果
    struct Expected: Codable {

        /// 操作後的完整訂單
        var order: ParityOrder
    }
}

// MARK: - ParitySubjectProtocol

extension OrderMutationParity: ParitySubjectProtocol {

    /// 合併、覆寫欄位、改名、移除開團與套用旗標的案例
    var cases: [ParityCase<Input>] {
        [
            paymentMergeCases,
            collectionMergeCases,
            noteMergeCases,
            fixedFeeMergeCases,
            rateFeeMergeCases,
            feeRuleMergeCases,
            rebuildCases,
            renameCases,
            feeRenameCases,
            flagsCases,
        ].flatMap { $0 }
    }

    /// 對訂單執行操作
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 操作後的完整訂單
    /// - Throws: 案例缺少操作需要的欄位時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        let order = input.order.ledgerOrder
        let result: LedgerOrder
        switch input.action {
        case .applyPaymentMethodFlags:
            let flags = try requiredField(input.paymentMethodFlags, "paymentMethodFlags", of: input)
            result = order.applyingPaymentMethodFlags(flags)

        case .merge:
            let secondary = try requiredField(input.secondaryOrder, "secondaryOrder", of: input)
            let now = try requiredField(input.nowEpochMillis, "nowEpochMillis", of: input)
            let cardless = try requiredField(
                input.cardlessPaymentMethods,
                "cardlessPaymentMethods",
                of: input
            )
            result = order.merged(with: secondary.ledgerOrder, now: now.date) {
                cardless.contains($0)
            }

        case .rebuild:
            let rebuild = try requiredField(input.rebuild, "rebuild", of: input)
            result = order.rebuilt(
                id: rebuild.id,
                status: rebuild.status,
                chargedAmount: rebuild.chargedAmount?.value,
                paymentReceiptStatus: rebuild.paymentReceiptStatus
            )

        case .removeCampaign:
            result = try order.removingCampaign(requiredField(input.name, "name", of: input))

        case .renameCampaign:
            let names = try renamedNames(of: input)
            result = order.renamingCampaign(from: names.oldName, to: names.newName)

        case .renameCategory:
            let names = try renamedNames(of: input)
            result = order.renamingCategory(from: names.oldName, to: names.newName)

        case .renameFeeItem:
            let names = try renamedNames(of: input)
            result = order.renamingFeeItem(from: names.oldName, to: names.newName)

        case .renameOrderSource:
            result = try order.renamingOrderSource(to: requiredField(input.name, "name", of: input))

        case .renamePaymentMethod:
            result = try order.renamingPaymentMethod(
                to: requiredField(input.name, "name", of: input)
            )

        case .renameReconciliationStatus:
            result = try order.renamingReconciliationStatus(
                to: requiredField(input.name, "name", of: input)
            )
        }
        return Expected(order: ParityOrder(result))
    }
}

// MARK: - Private Method

private extension OrderMutationParity {

    /// 主訂單：每個欄位都不是預設值，結果才看得出哪些欄位沿用主訂單
    var primaryBase: ParityOrder {
        ParityOrder(
            id: "a",
            customer: ParityOrder.Customer(name: "Amy", initials: "AM", tier: .vip),
            status: .partiallyArrived,
            currency: "JPY",
            dateEpochMillis: "2026-04-12T18:30:00.000+08:00",
            items: [ParityOrder.Item(name: "Tea", quantity: 2, unitPrice: 300)],
            itemCost: 600,
            domesticShipping: 60,
            internationalShipping: "80.5",
            foreignDomesticShipping: 40,
            chargedAmount: 1_000,
            cardlessDeductionAmount: 30,
            cardlessSupplementAmount: 10,
            orderSource: "Shop",
            categories: ["Tea", "Snacks"],
            paymentMethod: "Card",
            notes: "first",
            reconciliationStatus: "Checked",
            campaignNames: ["Spring"],
            paymentReceiptStatus: .pending,
            photos: [Data([1]), Data([2])],
            feeEntries: []
        )
    }

    /// 副訂單：與主訂單的每個欄位都不同，付款方式相同
    var secondaryBase: ParityOrder {
        ParityOrder(
            id: "b",
            customer: ParityOrder.Customer(name: "Bob", initials: "BO", tier: .regular),
            status: .confirmed,
            currency: "KRW",
            dateEpochMillis: "2026-04-10T09:00:00.000+08:00",
            items: [ParityOrder.Item(name: "Cup", quantity: 1, unitPrice: 1_100)],
            itemCost: 1_100,
            domesticShipping: 35,
            internationalShipping: "20.25",
            foreignDomesticShipping: 25,
            chargedAmount: 2_000,
            cardlessDeductionAmount: 50,
            cardlessSupplementAmount: 20,
            orderSource: "Mall",
            categories: ["Snacks", "Cups"],
            paymentMethod: "Card",
            notes: "second",
            reconciliationStatus: "Done",
            campaignNames: ["Spring", "Summer"],
            paymentReceiptStatus: .received,
            photos: [Data([3])],
            feeEntries: []
        )
    }

    /// 每個欄位都有值的訂單，含來源編號與算法各異的費用，給覆寫、改名與套用旗標使用
    var fullOrder: ParityOrder {
        edited(primaryBase) {
            $0.campaignNames = ["Spring", "Summer"]
            $0.mergedSourceIDs = ["x", "y"]
            $0.feeEntries = [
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
                ParityFeeEntry(name: "Handling fee", calculation: .fixedAmount, value: 15),
            ]
        }
    }

    /// 付款方式與對帳狀態的取捨：相同、只有一邊無卡、兩邊都無卡與兩邊都不是無卡
    var paymentMergeCases: [ParityCase<Input>] {
        [
            merge("merge same payment method", primaryBase, secondaryBase),
            merge(
                "merge same cardless payment method",
                primaryBase,
                secondaryBase,
                cardlessPaymentMethods: ["Card"]
            ),
            merge(
                "merge cardless secondary decides the payment method",
                primaryBase,
                edited(secondaryBase) {
                    $0.paymentMethod = "Installment"
                    $0.reconciliationStatus = "  Done  "
                },
                cardlessPaymentMethods: ["Installment"]
            ),
            merge(
                "merge cardless primary keeps the payment method",
                edited(primaryBase) { $0.paymentMethod = "Installment" },
                secondaryBase,
                cardlessPaymentMethods: ["Installment"]
            ),
            merge(
                "merge two different cardless payment methods",
                edited(primaryBase) { $0.paymentMethod = "Installment" },
                edited(secondaryBase) { $0.paymentMethod = "Layaway" },
                cardlessPaymentMethods: ["Installment", "Layaway"]
            ),
            merge(
                "merge two different payment methods that are not cardless",
                primaryBase,
                edited(secondaryBase) { $0.paymentMethod = "Cash" }
            ),
        ]
    }

    /// 開團與類別的聯集，以及來源編號被兩筆訂單的編號取代
    var collectionMergeCases: [ParityCase<Input>] {
        [
            merge(
                "merge categories and campaigns without overlap",
                edited(primaryBase) { $0.campaignNames = [] },
                edited(secondaryBase) {
                    $0.categories = ["Cups", "Gifts"]
                    $0.campaignNames = ["Spring"]
                }
            ),
            merge(
                "merge categories and campaigns that repeat",
                edited(primaryBase) {
                    $0.categories = ["Tea", "Snacks", "Tea"]
                    $0.campaignNames = ["Spring", "Summer"]
                },
                edited(secondaryBase) {
                    $0.categories = ["Cups", "Snacks"]
                    $0.campaignNames = ["Summer", "Autumn", "Spring"]
                }
            ),
            merge(
                "merge orders without categories and campaigns",
                edited(primaryBase) {
                    $0.categories = []
                    $0.campaignNames = []
                },
                edited(secondaryBase) {
                    $0.categories = []
                    $0.campaignNames = []
                }
            ),
            merge(
                "merge replaces the merged source ids of the primary",
                edited(primaryBase) { $0.mergedSourceIDs = ["x", "y"] },
                edited(secondaryBase) { $0.mergedSourceIDs = ["z"] }
            ),
        ]
    }

    /// 備註合併的四個分支，備註頭尾有半形空格、Tab、換行與全形空白
    var noteMergeCases: [ParityCase<Input>] {
        [
            merge(
                "merge notes of both orders",
                edited(primaryBase) { $0.notes = " first\t" },
                edited(secondaryBase) { $0.notes = "\nsecond " }
            ),
            merge(
                "merge notes with ideographic spaces and whitespace inside",
                edited(primaryBase) { $0.notes = "\u{3000}line 1\n\n  line 2\u{3000}\t" },
                edited(secondaryBase) { $0.notes = " \u{3000}second\tend\n" }
            ),
            merge(
                "merge notes when only the primary has notes",
                edited(primaryBase) { $0.notes = "\u{3000}first\t" },
                edited(secondaryBase) { $0.notes = "\n \t\u{3000}" }
            ),
            merge(
                "merge notes when only the secondary has notes",
                edited(primaryBase) { $0.notes = "  \u{3000}\n" },
                edited(secondaryBase) { $0.notes = "\tsecond\u{3000}" }
            ),
            merge(
                "merge notes made only of whitespace",
                edited(primaryBase) { $0.notes = " \t" },
                edited(secondaryBase) { $0.notes = "\u{3000}\n" }
            ),
            merge(
                "merge orders without notes",
                edited(primaryBase) { $0.notes = "" },
                edited(secondaryBase) { $0.notes = "" }
            ),
        ]
    }

    /// 同名同規則的固定金額相加，不夾限
    var fixedFeeMergeCases: [ParityCase<Input>] {
        [
            feeMerge(
                "merge fixed fees with the same rule add",
                primaryFees: [
                    ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: "30.5"),
                ],
                secondaryFees: [
                    ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 45),
                ]
            ),
            feeMerge(
                "merge fixed fees keep the rounding of the same rule",
                primaryFees: [
                    ParityFeeEntry(
                        name: "Fee",
                        calculation: .fixedAmount,
                        rounding: .roundUp,
                        value: "30.4",
                        origin: .orderSource
                    ),
                ],
                secondaryFees: [
                    ParityFeeEntry(
                        name: "Fee",
                        calculation: .fixedAmount,
                        rounding: .roundUp,
                        value: "45.2",
                        origin: .paymentMethod
                    ),
                ]
            ),
            feeMerge(
                "merge fixed fees with negative values are not clamped",
                primaryFees: [
                    ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: -5),
                ],
                secondaryFees: [
                    ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: -3),
                ]
            ),
        ]
    }

    /// 同名比例費用的加權、二次捨入、沿用費率與夾限
    var rateFeeMergeCases: [ParityCase<Input>] {
        [
            feeMerge(
                "merge proportional fees weighted by charged amount",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.05")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.03")]
            ),
            feeMerge(
                "merge proportional fees weighted by foreign card payment",
                primaryFees: [
                    ParityFeeEntry(
                        name: "Fee",
                        rateBase: .foreignCardPayment,
                        rounding: .roundHalfUp,
                        value: "0.05",
                        origin: .paymentMethod
                    ),
                ],
                secondaryFees: [
                    ParityFeeEntry(
                        name: "Fee",
                        rateBase: .foreignCardPayment,
                        rounding: .roundHalfUp,
                        value: "0.03"
                    ),
                ]
            ),
            feeMerge(
                "merge proportional fees that would round twice",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.0366")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.0367")],
                primaryCharged: 10_000_001,
                secondaryCharged: 9_999_999
            ),
            feeMerge(
                "merge proportional fees with the same rate keep it",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.03666")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.03666")],
                primaryCharged: 12_000,
                secondaryCharged: 8_000
            ),
            feeMerge(
                "merge proportional fees when only the secondary has a base amount",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.02")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.03666")],
                primaryCharged: 0,
                secondaryCharged: 1_000
            ),
            feeMerge(
                "merge proportional fees when only the primary has a base amount",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.03666")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.02")],
                primaryCharged: 1_000,
                secondaryCharged: 0
            ),
            feeMerge(
                "merge proportional fees when both base amounts are zero",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.05")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.03")],
                primaryCharged: 0,
                secondaryCharged: 0
            ),
            feeMerge(
                "merge proportional fees with a weighted rate above one",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "1.2")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "1.4")]
            ),
            feeMerge(
                "merge proportional fees with a weighted rate below zero",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "-0.1")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "-0.3")]
            ),
            feeMerge(
                "merge proportional fees with the same rate above one",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "1.2")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "1.2")]
            ),
        ]
    }

    /// 同名費用的規則不同而改成固定金額，以及只有一邊有的費用與排列順序
    var feeRuleMergeCases: [ParityCase<Input>] {
        [
            feeMerge(
                "merge fees with different calculation become a fixed amount",
                primaryFees: [
                    ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 30),
                ],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.05")]
            ),
            feeMerge(
                "merge fees with different rate base become a fixed amount",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.05")],
                secondaryFees: [
                    ParityFeeEntry(name: "Fee", rateBase: .foreignCardPayment, value: "0.03"),
                ]
            ),
            feeMerge(
                "merge fees with different rounding become a fixed amount",
                primaryFees: [
                    ParityFeeEntry(name: "Fee", rounding: .roundHalfUp, value: "0.0333"),
                ],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.0333")]
            ),
            feeMerge(
                "merge fee only in the primary",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.04")],
                secondaryFees: []
            ),
            feeMerge(
                "merge fees only in the secondary",
                primaryFees: [],
                secondaryFees: [
                    ParityFeeEntry(name: "Fee", value: "0.04"),
                    ParityFeeEntry(name: "Side fee", calculation: .fixedAmount, value: 20),
                ]
            ),
            feeMerge(
                "merge fees keep the primary order and put secondary only fees last",
                primaryFees: [
                    ParityFeeEntry(name: "Fee A", value: "0.02", origin: .orderSource),
                    ParityFeeEntry(name: "Fee B", calculation: .fixedAmount, value: 10),
                ],
                secondaryFees: [
                    ParityFeeEntry(name: "Fee C", value: "0.01"),
                    ParityFeeEntry(name: "Fee B", calculation: .fixedAmount, value: 5),
                    ParityFeeEntry(name: "Fee A", value: "0.04"),
                ]
            ),
        ]
    }

    /// 只覆寫指定欄位，其餘欄位沿用
    var rebuildCases: [ParityCase<Input>] {
        [
            ParityCase(
                name: "rebuild status and payment receipt status only",
                input: Input(
                    action: .rebuild,
                    order: fullOrder,
                    rebuild: Rebuild(status: .arrived, paymentReceiptStatus: .received)
                )
            ),
            ParityCase(
                name: "rebuild id and charged amount only",
                input: Input(
                    action: .rebuild,
                    order: fullOrder,
                    rebuild: Rebuild(id: "m", chargedAmount: "1800.5")
                )
            ),
        ]
    }

    /// 付款方式、訂單來源、商品類別、對帳狀態與開團的改名，以及開團的移除
    var renameCases: [ParityCase<Input>] {
        [
            makeCase(
                "rename payment method",
                .renamePaymentMethod,
                order: fullOrder,
                name: "Debit"
            ),
            makeCase(
                "rename order source",
                .renameOrderSource,
                order: fullOrder,
                name: "Outlet"
            ),
            makeCase(
                "rename reconciliation status",
                .renameReconciliationStatus,
                order: fullOrder,
                name: "Verified"
            ),
            makeCase(
                "rename category",
                .renameCategory,
                order: fullOrder,
                oldName: "Snacks",
                newName: "Gifts"
            ),
            makeCase(
                "rename category that is absent",
                .renameCategory,
                order: fullOrder,
                oldName: "Cups",
                newName: "Gifts"
            ),
            makeCase(
                "rename category that appears twice",
                .renameCategory,
                order: edited(fullOrder) { $0.categories = ["Tea", "Snacks", "Tea"] },
                oldName: "Tea",
                newName: "Cups"
            ),
            makeCase(
                "rename category into another category",
                .renameCategory,
                order: fullOrder,
                oldName: "Tea",
                newName: "Snacks"
            ),
            makeCase(
                "rename campaign",
                .renameCampaign,
                order: fullOrder,
                oldName: "Spring",
                newName: "Autumn"
            ),
            makeCase(
                "rename campaign that is absent",
                .renameCampaign,
                order: fullOrder,
                oldName: "Winter",
                newName: "Autumn"
            ),
            makeCase(
                "remove campaign",
                .removeCampaign,
                order: fullOrder,
                name: "Spring"
            ),
            makeCase(
                "remove campaign that is absent",
                .removeCampaign,
                order: fullOrder,
                name: "Winter"
            ),
            makeCase(
                "remove campaign that appears twice",
                .removeCampaign,
                order: edited(fullOrder) { $0.campaignNames = ["Spring", "Summer", "Spring"] },
                name: "Spring"
            ),
        ]
    }

    /// 費用改名：沒有舊名稱、單純改名、撞到前後的同名費用，以及不能相加而併成固定金額
    var feeRenameCases: [ParityCase<Input>] {
        let listedFees = [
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
        let collidingFees = [
            ParityFeeEntry(name: "Fee A", value: "0.02", origin: .orderSource),
            ParityFeeEntry(name: "Fee B", calculation: .fixedAmount, value: 10),
            ParityFeeEntry(name: "Fee C", value: "0.03", origin: .paymentMethod),
        ]
        return [
            feeRename(
                "rename fee item that is not listed",
                from: "Missing fee",
                to: "Other fee",
                entries: listedFees
            ),
            feeRename(
                "rename fee item",
                from: "Platform fee",
                to: "Service fee",
                entries: listedFees
            ),
            feeRename(
                "rename fee item to its own name",
                from: "Card fee",
                to: "Card fee",
                entries: listedFees
            ),
            feeRename(
                "rename fee item into an earlier one",
                from: "Fee C",
                to: "Fee A",
                entries: collidingFees
            ),
            feeRename(
                "rename fee item into a later one",
                from: "Fee A",
                to: "Fee C",
                entries: collidingFees
            ),
            feeRename(
                "rename fee item into one with another calculation",
                from: "Fee A",
                to: "Fee B",
                entries: collidingFees
            ),
            feeRename(
                "rename fee item into one that rounds",
                from: "Fee A",
                to: "Fee B",
                entries: [
                    ParityFeeEntry(name: "Fee A", rounding: .roundUp, value: "0.0333"),
                    ParityFeeEntry(name: "Fee B", rounding: .roundUp, value: "0.0222"),
                ]
            ),
        ]
    }

    /// 付款方式旗標：無卡的折抵上限與負值、銀行轉帳、兩者皆非、兩者皆是與收款為負
    var flagsCases: [ParityCase<Input>] {
        [
            flagsCase(
                "flags cardless caps the deduction at the charged amount",
                PaymentMethodFlags(isCardless: true, isBankTransfer: false),
                edited(primaryBase) {
                    $0.chargedAmount = 500
                    $0.cardlessDeductionAmount = 800
                    $0.cardlessSupplementAmount = 30
                    $0.reconciliationStatus = " Checked "
                }
            ),
            flagsCase(
                "flags cardless keeps a deduction within the charged amount",
                PaymentMethodFlags(isCardless: true, isBankTransfer: false),
                edited(primaryBase) {
                    $0.chargedAmount = 500
                    $0.cardlessDeductionAmount = 200
                    $0.cardlessSupplementAmount = 30
                }
            ),
            flagsCase(
                "flags cardless sets negative amounts to zero",
                PaymentMethodFlags(isCardless: true, isBankTransfer: false),
                edited(primaryBase) {
                    $0.chargedAmount = 500
                    $0.cardlessDeductionAmount = -50
                    $0.cardlessSupplementAmount = -20
                }
            ),
            flagsCase(
                "flags bank transfer keeps the trimmed reconciliation status",
                PaymentMethodFlags(isCardless: false, isBankTransfer: true),
                edited(primaryBase) {
                    $0.chargedAmount = 500
                    $0.cardlessDeductionAmount = 80
                    $0.cardlessSupplementAmount = 30
                    $0.reconciliationStatus = "  Done  "
                }
            ),
            flagsCase(
                "flags neither clears the amounts and the reconciliation status",
                PaymentMethodFlags(isCardless: false, isBankTransfer: false),
                edited(primaryBase) {
                    $0.chargedAmount = 500
                    $0.cardlessDeductionAmount = 80
                    $0.cardlessSupplementAmount = 30
                    $0.reconciliationStatus = "Done"
                }
            ),
            flagsCase(
                "flags cardless and bank transfer together",
                PaymentMethodFlags(isCardless: true, isBankTransfer: true),
                edited(primaryBase) {
                    $0.chargedAmount = 500
                    $0.cardlessDeductionAmount = 800
                    $0.cardlessSupplementAmount = 30
                    $0.reconciliationStatus = " Done "
                }
            ),
            flagsCase(
                "flags cardless with a negative charged amount",
                PaymentMethodFlags(isCardless: true, isBankTransfer: false),
                edited(primaryBase) {
                    $0.chargedAmount = -100
                    $0.cardlessDeductionAmount = 50
                    $0.cardlessSupplementAmount = 20
                    $0.reconciliationStatus = "Done"
                }
            ),
        ]
    }

    /// 複製訂單並修改欄位
    ///
    /// - Parameters:
    ///   - order: 要複製的訂單
    ///   - edit: 修改欄位的內容
    /// - Returns: 修改後的訂單
    func edited(_ order: ParityOrder, _ edit: (inout ParityOrder) -> Void) -> ParityOrder {
        var copy = order
        edit(&copy)
        return copy
    }

    /// 建立合併兩筆訂單的案例，合併當下的時間固定在副訂單之後
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - primary: 主訂單
    ///   - secondary: 副訂單
    ///   - cardlessPaymentMethods: 屬於無卡付款的付款方式名稱
    /// - Returns: 案例
    func merge(
        _ name: String,
        _ primary: ParityOrder,
        _ secondary: ParityOrder,
        cardlessPaymentMethods: [String] = []
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                action: .merge,
                order: primary,
                secondaryOrder: secondary,
                nowEpochMillis: "2026-04-20T09:30:00.000+08:00",
                cardlessPaymentMethods: cardlessPaymentMethods
            )
        )
    }

    /// 建立只差費用與收款金額的合併案例，兩筆訂單的付款方式相同
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - primaryFees: 主訂單的費用
    ///   - secondaryFees: 副訂單的費用
    ///   - primaryCharged: 主訂單的收款金額
    ///   - secondaryCharged: 副訂單的收款金額
    /// - Returns: 案例
    func feeMerge(
        _ name: String,
        primaryFees: [ParityFeeEntry],
        secondaryFees: [ParityFeeEntry],
        primaryCharged: CanonicalDecimal = 1_000,
        secondaryCharged: CanonicalDecimal = 2_000
    ) -> ParityCase<Input> {
        merge(
            name,
            edited(primaryBase) {
                $0.chargedAmount = primaryCharged
                $0.feeEntries = primaryFees
            },
            edited(secondaryBase) {
                $0.chargedAmount = secondaryCharged
                $0.feeEntries = secondaryFees
            }
        )
    }

    /// 建立對訂單做一次改名或移除的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - action: 對訂單執行的操作
    ///   - order: 操作前的訂單
    ///   - targetName: 改名後的名稱，或要移除的開團名稱
    ///   - oldName: 舊名稱
    ///   - newName: 新名稱
    /// - Returns: 案例
    func makeCase(
        _ name: String,
        _ action: Action,
        order: ParityOrder,
        name targetName: String? = nil,
        oldName: String? = nil,
        newName: String? = nil
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                action: action,
                order: order,
                name: targetName,
                oldName: oldName,
                newName: newName
            )
        )
    }

    /// 建立費用改名的案例，費用清單放在主訂單上
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - oldName: 舊的費用名稱
    ///   - newName: 新的費用名稱
    ///   - entries: 主訂單的費用清單
    /// - Returns: 案例
    func feeRename(
        _ name: String,
        from oldName: String,
        to newName: String,
        entries: [ParityFeeEntry]
    ) -> ParityCase<Input> {
        makeCase(
            name,
            .renameFeeItem,
            order: edited(primaryBase) { $0.feeEntries = entries },
            oldName: oldName,
            newName: newName
        )
    }

    /// 建立套用付款方式旗標的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - flags: 付款方式旗標
    ///   - order: 套用前的訂單
    /// - Returns: 案例
    func flagsCase(
        _ name: String,
        _ flags: PaymentMethodFlags,
        _ order: ParityOrder
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(action: .applyPaymentMethodFlags, order: order, paymentMethodFlags: flags)
        )
    }

    /// 取出操作需要的欄位
    ///
    /// - Parameters:
    ///   - value: 案例輸入內的欄位
    ///   - field: 欄位名稱
    ///   - input: 案例輸入
    /// - Returns: 欄位的值
    /// - Throws: 欄位缺值時拋出 `ParityFixtureError.invalidInput`
    func requiredField<Value>(
        _ value: Value?,
        _ field: String,
        of input: Input
    ) throws(ParityFixtureError) -> Value {
        guard let value else {
            throw .invalidInput(reason: "\(input.action.rawValue) 需要 \(field)")
        }
        return value
    }

    /// 取出改名操作的舊名稱與新名稱
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 舊名稱與新名稱
    /// - Throws: 缺少其中一個名稱時拋出 `ParityFixtureError.invalidInput`
    func renamedNames(
        of input: Input
    ) throws(ParityFixtureError) -> (oldName: String, newName: String) {
        let oldName = try requiredField(input.oldName, "oldName", of: input)
        let newName = try requiredField(input.newName, "newName", of: input)
        return (oldName, newName)
    }
}
