//
//  QuoteFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import Foundation

/// 報價試算工具狀態
@Reducer
struct QuoteFeature {

    // MARK: - State

    /// 報價試算狀態
    @ObservableState
    struct State: Equatable, Sendable {

        /// 匯率與來源幣別，由 ``QuoteRateFeature`` 維護
        var rateSource = QuoteRateFeature.State()

        /// 來源幣別下的商品本金
        var itemPrice: Decimal = 0

        /// 來源幣別下的來源國當地運費，折合 TWD 時除以匯率
        var foreignDomesticShipping: Decimal = 0

        /// 國內運費 (TWD)，直接以新台幣輸入，不乘匯率
        var domesticShippingTWD: Decimal = 0

        /// 國際運費 (TWD)
        var internationalShippingTWD: Decimal = 0

        /// 目標毛利百分比，0 至 100，30 代表 30%
        var targetMarginPercent: Decimal = 0

        /// 選定的訂單來源名稱；空字串代表尚未選擇
        var orderSource = ""

        /// 選定的付款方式名稱；空字串代表尚未選擇，要先選訂單來源才能選
        var paymentMethod = ""

        /// 報價套用的費用清單，建立時由主檔帶入，之後只隨訂單來源、付款方式與使用者編輯而變動
        var feeEntries: [OrderFeeEntry] = []

        /// 目前持有鍵盤焦點的數字欄位，缺值代表鍵盤已收起
        var focusedField: Field?

        /// 目前呈現的幣別、訂單來源、付款方式或費用項目選擇器；`nil` 表示沒有呈現
        @Presents var destination: Destination.State?

        /// 主檔目錄，報價只讀取，不寫入
        @SharedReader(.lookupCatalog) var lookupCatalog: LookupCatalog

        /// 商品本金折合 TWD
        var itemTWD: Decimal {
            rateSource.twdAmount(for: itemPrice)
        }

        /// 來源國當地運費折合 TWD
        var foreignDomesticTWD: Decimal {
            rateSource.twdAmount(for: foreignDomesticShipping)
        }

        /// 國外刷卡支付金額折合 TWD，商品本金與來源國當地運費先以來源幣別相加再換算
        ///
        /// - Note: 分開換算再相加會累積兩次截斷，合計剛好是整數時會略小，捨去尾數的費用因此少 1 元
        var foreignCardPaymentTWD: Decimal {
            rateSource.twdAmount(for: itemPrice + foreignDomesticShipping)
        }

        /// 小計 TWD：商品本金、三種運費、固定金額費用與以國外刷卡支付金額計算的費用，不含以收款計算的比例費用
        var subtotalTWD: Decimal {
            // 篩選出的費用都不用收款基準，所以收款基準金額傳 0
            let feeBases = FeeBaseAmounts(
                foreignCardPayment: foreignCardPaymentTWD,
                chargedAmount: 0
            )
            let feeAmounts = feeEntries
                .filter { $0.calculation == .fixedAmount || $0.rateBase == .foreignCardPayment }
                .map { $0.amount(on: feeBases) }
                .reduce(0, +)
            return foreignCardPaymentTWD
                + domesticShippingTWD
                + internationalShippingTWD
                + feeAmounts
        }

        /// 以收款計算的比例費用數值合計，是比例 (0.07 代表 7%) 不是百分比，會隨售價增加，所以從可用比例扣除
        var chargedAmountRateTotal: Decimal {
            feeEntries
                .filter { $0.calculation == .rate && $0.rateBase == .chargedAmount }
                .map(\.value)
                .reduce(0, +)
        }

        /// 可用比例 (0 至 1)：一減去目標毛利，再減去以收款計算的比例費用合計
        var availableShare: Decimal {
            1 - targetMarginPercent / 100 - chargedAmountRateTotal
        }

        /// 是否還有比例留給成本；沒有時算不出建議售價，也不顯示獲利與毛利
        var hasAvailableShare: Bool {
            availableShare > 0
        }

        /// 建議售價：小計除以可用比例，無條件進位到 10 元；沒有可用比例時為 `nil`
        var suggestedTWD: Decimal? {
            guard hasAvailableShare else {
                return nil
            }
            var rounded = Decimal()
            var source = subtotalTWD / availableShare / 10
            NSDecimalRound(
                &rounded,
                &source,
                0,
                .up
            )
            return rounded * 10
        }

        /// 以建議售價當收款算出的財務摘要，費用沿用和訂單相同的計算；``suggestedTWD`` 為 `nil` 時一併為 `nil`
        var estimatedSummary: OrderSummary? {
            guard let suggestedTWD else {
                return nil
            }
            return OrderSummary(
                itemCost: itemTWD,
                domesticShipping: domesticShippingTWD,
                internationalShipping: internationalShippingTWD,
                foreignDomesticShipping: foreignDomesticTWD,
                feeBases: FeeBaseAmounts(
                    foreignCardPayment: foreignCardPaymentTWD,
                    chargedAmount: suggestedTWD
                ),
                cardlessSupplementAmount: 0,
                cardlessDeductionAmount: 0,
                feeEntries: feeEntries
            )
        }

        /// 預估獲利；``suggestedTWD`` 為 `nil` 時一併為 `nil`
        var estimatedProfitTWD: Decimal? {
            estimatedSummary?.profit
        }

        /// 預估毛利率百分比，30 代表 30%；無建議售價或售價為零時為 `nil`
        var estimatedMarginPercent: Decimal? {
            guard let estimatedSummary, estimatedSummary.revenue != 0 else {
                return nil
            }
            return estimatedSummary.margin * 100
        }

        /// 成本拆解卡顯示的總成本 TWD；有建議售價時取預估摘要的總成本
        var displayedTotalCostTWD: Decimal {
            // 沒有建議售價時拆解卡不列任何金額，退回小計只為讓 `costShare(of:)` 的分母有值
            estimatedSummary?.totalCost ?? subtotalTWD
        }

        /// 成本拆解卡的逐項明細，沿用訂單的成本明細：商品、三種運費與依名稱排序的逐筆費用，費用依明細順序輪流配色
        ///
        /// - Note: 各項金額相加等於 ``displayedTotalCostTWD``
        /// - Note: 沒有建議售價時，收款基準費用的金額算不出來，為 `nil`，拆解卡改顯示說明
        var breakdownItems: [BreakdownItem]? {
            guard let lines = estimatedSummary?.costLines else {
                return nil
            }
            var items: [BreakdownItem] = []
            var feeCount = 0
            for line in lines {
                items.append(BreakdownItem(line: line, feeIndex: feeCount))
                if case .fee = line.kind {
                    feeCount += 1
                }
            }
            return items
        }

        /// 預覽與畫面使用的建議售價；無可用匯率或無法計算時為 `nil`
        var displayedSuggestedTWD: Decimal? {
            guard rateSource.hasUsableRate else {
                return nil
            }
            return suggestedTWD
        }

        /// 建議售價 hero 卡下方要顯示的訊息種類
        var heroMessage: HeroMessage {
            guard rateSource.hasUsableRate else {
                return .rateUnavailable
            }
            guard hasAvailableShare else {
                return .marginTooHigh
            }
            guard let estimatedProfitTWD, let estimatedMarginPercent else {
                return .noEstimate
            }
            return .estimate(profitTWD: estimatedProfitTWD, marginPercent: estimatedMarginPercent)
        }

        /// 付款方式是否可以選擇；要先選訂單來源，選擇器才列得出該來源接受的付款方式
        var isPaymentMethodSelectable: Bool {
            !orderSource.isEmpty
        }

        /// 訂單來源選擇器的選項，列出主檔的全部訂單來源名稱，順序與主檔相同
        var orderSourceOptions: [String] {
            lookupCatalog.orderSources
        }

        /// 付款方式選擇器的選項，只列目前訂單來源接受的付款方式並依名稱排序；尚未選訂單來源或來源不在主檔時為空
        var paymentMethodOptions: [String] {
            OrderFeeEntryResolver.acceptedPaymentMethodNames(
                of: orderSource,
                orderSources: lookupCatalog.orderSourceInfos
            )
        }

        /// 費用項目選擇器的選項，列出主檔中尚未在費用清單的費用項目名稱，依名稱排序
        var addableFeeItemNames: [String] {
            OrderFeeEntryResolver
                .addableFeeItems(feeItems: lookupCatalog.feeItems, entries: feeEntries)
                .map(\.name)
        }

        /// 以輸入值與費用清單建立報價狀態；未帶入費用清單時，由主檔帶入新訂單自動帶入的費用
        ///
        /// - Parameters:
        ///   - rateSource: 匯率與來源幣別
        ///   - itemPrice: 來源幣別下的商品本金
        ///   - foreignDomesticShipping: 來源幣別下的來源國當地運費
        ///   - domesticShippingTWD: 國內運費 (TWD)
        ///   - internationalShippingTWD: 國際運費 (TWD)
        ///   - targetMarginPercent: 目標毛利百分比，0 至 100
        ///   - orderSource: 訂單來源名稱，空字串代表尚未選擇
        ///   - paymentMethod: 付款方式名稱，空字串代表尚未選擇
        ///   - feeEntries: 費用清單；`nil` 時由主檔帶入，傳入時原樣使用
        ///   - focusedField: 目前持有鍵盤焦點的欄位，`nil` 代表鍵盤已收起
        init(
            rateSource: QuoteRateFeature.State = QuoteRateFeature.State(),
            itemPrice: Decimal = 0,
            foreignDomesticShipping: Decimal = 0,
            domesticShippingTWD: Decimal = 0,
            internationalShippingTWD: Decimal = 0,
            targetMarginPercent: Decimal = 0,
            orderSource: String = "",
            paymentMethod: String = "",
            feeEntries: [OrderFeeEntry]? = nil,
            focusedField: Field? = nil
        ) {
            self.rateSource = rateSource
            self.itemPrice = itemPrice
            self.foreignDomesticShipping = foreignDomesticShipping
            self.domesticShippingTWD = domesticShippingTWD
            self.internationalShippingTWD = internationalShippingTWD
            self.targetMarginPercent = targetMarginPercent
            self.orderSource = orderSource
            self.paymentMethod = paymentMethod
            self.focusedField = focusedField
            if let feeEntries {
                self.feeEntries = feeEntries
            } else {
                let feeItems = lookupCatalog.feeItems
                self.feeEntries = OrderFeeEntryResolver.newOrderEntries(feeItems: feeItems)
            }
        }

        /// 成本拆解卡的一列：種類識別、標題、金額與語意色調
        struct BreakdownItem: Equatable, Identifiable, Sendable {

            /// 以成本明細種類的識別字串作為穩定識別值
            let id: String

            /// 拆解項目的標題，區分 catalog key 與使用者資料
            let title: Title

            /// 拆解項目金額 TWD
            let value: Decimal

            /// 畫面應使用的色調
            let tone: Tone

            /// 由成本明細的一個區塊建立，標題與色調依區塊的種類決定
            ///
            /// - Parameters:
            ///   - line: 成本明細的一個區塊
            ///   - feeIndex: 費用項目在明細順序中的位置，從 0 起算；固定區塊不使用
            init(line: OrderSummary.CostLine, feeIndex: Int) {
                id = line.kind.identifier
                value = line.amount
                switch line.kind {
                case .itemCost:
                    title = .catalog("orders.detail.label.itemCost")
                    tone = .accent

                case .domesticShipping:
                    title = .catalog("quote.calculator.label.domesticShipping")
                    tone = .indigo

                case .internationalShipping:
                    title = .catalog("orders.detail.label.internationalShipping")
                    tone = .purple

                case .foreignDomesticShipping:
                    title = .catalog("quote.calculator.label.localShipping")
                    tone = .teal

                case .fee(let name):
                    title = .verbatim(name)
                    tone = .feeTone(at: feeIndex)
                }
            }

            /// 拆解項目的標題，固定區塊是 catalog key，費用項目是使用者資料
            enum Title: Equatable, Sendable {

                /// 固定區塊的標題，以 catalog key 攜帶，隨 App 語言翻譯
                ///
                /// - Parameter resource: 標題的 catalog key
                case catalog(LocalizedStringResource)

                /// 費用項目的標題，是使用者輸入的名稱，原樣顯示、不查翻譯
                ///
                /// - Parameter name: 費用名稱
                case verbatim(String)
            }

            /// 拆解項目使用的語意色調，由畫面轉成色盤顏色
            enum Tone: Equatable, Sendable {

                /// 商品成本的強調色調
                case accent

                /// 國內運費的靛色色調
                case indigo

                /// 國際運費的紫色色調
                case purple

                /// 來源國當地運費的藍綠色調
                case teal

                /// 費用項目輪流使用的第一個色調
                case orange

                /// 費用項目輪流使用的第二個色調
                case pink

                /// 費用項目輪流使用的第三個色調
                case yellow

                /// 依費用項目在明細順序中的位置取得色調，依序輪流使用橘、粉紅、黃，超過三項時重複
                ///
                /// - Parameter index: 費用項目的位置，從 0 起算
                /// - Returns: 該位置的費用色調
                static func feeTone(at index: Int) -> Tone {
                    // 寫出型別前綴：陣列內的前置點色調名稱會被色相掃描當成系統色
                    let rotation = [Tone.orange, Tone.pink, Tone.yellow]
                    return rotation[index % rotation.count]
                }
            }
        }

        /// 報價輸入欄的焦點識別值，依畫面由上而下排列
        enum Field: Hashable, Sendable {

            /// 商品本金
            case itemPrice

            /// 來源國當地運費
            case foreignDomesticShipping

            /// 國內運費
            case domesticShippingTWD

            /// 國際運費
            case internationalShippingTWD

            /// 目標毛利率
            case targetMarginPercent

            /// 費用清單內某筆費用的數值，以費用名稱定位
            ///
            /// - Parameter name: 費用名稱
            case feeValue(name: String)
        }

        /// 依 App 語言組出可用比例用盡的提示：目標毛利加上以售價收取的費用必須低於 100%
        ///
        /// - Parameter locale: 用於格式化百分比與解析提示的地區設定
        /// - Returns: 含比例上限的本地化提示
        func targetMarginLimitMessage(locale: Locale) -> LocalizedStringResource {
            let limit = 1.0.formatted(.percentUpToOneFractionDigit(locale: locale))
            return LocalizedStringResource(
                "quote.calculator.message.availableShareLimitNotice",
                defaultValue: "\(limit)"
            )
        }

        /// 依 App 語言組出預估獲利與預估毛利率的提示
        ///
        /// - Parameters:
        ///   - profitTWD: 預估獲利
        ///   - marginPercent: 預估毛利率百分比，30 代表 30%
        ///   - locale: 用於格式化金額與百分比、解析提示的地區設定
        /// - Returns: 含預估獲利金額與預估毛利率的本地化提示
        func estimatedProfitMessage(
            profitTWD: Decimal,
            marginPercent: Decimal,
            locale: Locale
        ) -> LocalizedStringResource {
            let profit = profitTWD.formatted(.twd(locale: locale))
            let margin = (marginPercent / 100).formatted(
                .percent.precision(.fractionLength(1)).locale(locale)
            )
            return LocalizedStringResource(
                "quote.calculator.label.estimatedProfit",
                defaultValue: "\(profit)\(margin)"
            )
        }

        /// 計算單一成本項目占目前總成本的比例
        ///
        /// - Parameter value: 成本項目的金額
        /// - Returns: 項目占總成本的比例，總成本不足一時以一作為分母
        func costShare(of value: Decimal) -> Double {
            let total = max(displayedTotalCostTWD, 1)
            return NSDecimalNumber(decimal: value / total).doubleValue
        }

        /// 選定訂單來源：換掉來源帶入的費用；原付款方式仍被新來源接受時保留並換成新組合的費用，否則清空付款方式
        ///
        /// - Parameter name: 選定的訂單來源名稱
        mutating func selectOrderSource(_ name: String) {
            let resolution = OrderFeeEntryResolver.selectingOrderSource(
                name,
                entries: feeEntries,
                paymentMethod: paymentMethod,
                feeItems: lookupCatalog.feeItems,
                orderSources: lookupCatalog.orderSourceInfos
            )
            orderSource = name
            paymentMethod = resolution.paymentMethod
            feeEntries = resolution.entries
        }

        /// 選定付款方式：換成目前訂單來源與該付款方式組合的費用；尚未選訂單來源時不處理
        ///
        /// - Parameter name: 選定的付款方式名稱
        mutating func selectPaymentMethod(_ name: String) {
            guard !orderSource.isEmpty else {
                return
            }
            feeEntries = OrderFeeEntryResolver.selectingPaymentMethod(
                name,
                entries: feeEntries,
                orderSource: orderSource,
                feeItems: lookupCatalog.feeItems,
                orderSources: lookupCatalog.orderSourceInfos
            )
            paymentMethod = name
        }

        /// 費用數值欄顯示的數值，以名稱定位；比例費用是百分比，固定金額是新台幣金額
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 該筆費用的數值，清單內找不到時為零
        /// - Note: 數值欄寫入後會立即讀回，畫面的繫結必須經這裡讀目前狀態，不能讀畫面建立時的費用副本
        func feeInputValue(named name: String) -> Decimal {
            guard let entry = feeEntries.first(where: { $0.name == name }) else {
                return 0
            }
            return entry.inputValue
        }

        /// 改變某筆費用的數值，以名稱定位；比例費用以百分比寫入並夾在 0% 至 100%，固定金額夾到不小於零
        ///
        /// - Parameters:
        ///   - name: 費用名稱，清單內找不到時不處理
        ///   - value: 新數值；比例費用傳百分比 (4.56 代表 4.56%)，固定金額傳新台幣金額
        mutating func changeFeeValue(named name: String, to value: Decimal) {
            guard let index = feeEntries.firstIndex(where: { $0.name == name }) else {
                return
            }
            let entry = feeEntries[index]
            feeEntries[index] = entry.replacingInputValue(value).clampedToValidRange()
        }

        /// 加入主檔中尚未在費用清單的費用項目，數值取預設值、來源為其他；已在清單或主檔找不到時不處理
        ///
        /// - Parameter name: 要加入的費用項目名稱
        mutating func addFeeItem(named name: String) {
            feeEntries = OrderFeeEntryResolver.addingFeeItem(
                named: name,
                to: feeEntries,
                feeItems: lookupCatalog.feeItems
            )
        }
    }

    // MARK: - Action

    /// 報價試算事件
    @CasePathable
    enum Action: BindableAction {

        /// SwiftUI 雙向繫結
        ///
        /// - Parameter action: 要寫入報價試算狀態的繫結變更
        case binding(BindingAction<State>)

        /// 使用者可直接操作的報價試算事件
        ///
        /// - Parameter action: 使用者在報價試算畫面執行的操作
        case view(View)

        /// 幣別、訂單來源、付款方式或費用項目選擇器的事件
        ///
        /// - Parameter action: 呈現、關閉或目的地內部的事件
        case destination(PresentationAction<Destination.Action>)

        /// 匯率來源事件
        ///
        /// - Parameter action: ``QuoteRateFeature`` 的事件
        case rateSource(QuoteRateFeature.Action)

        /// 報價試算畫面事件
        @CasePathable
        enum View {

            /// 畫面出現時載入匯率與幣別清單
            case task

            /// 使用者要求重新載入匯率
            case retryTapped

            /// 使用者點擊來源幣別按鈕，開啟幣別選擇 sheet
            case currencyPickerTapped

            /// 使用者在幣別選擇 sheet 選定來源幣別
            ///
            /// - Parameter code: 使用者選定的 ISO code 字串
            case currencySelected(String)

            /// 使用者點擊訂單來源列，開啟訂單來源選擇器
            case orderSourcePickerTapped

            /// 使用者選定訂單來源
            ///
            /// - Parameter name: 使用者選定的訂單來源名稱
            case orderSourceSelected(String)

            /// 使用者點擊付款方式列，開啟付款方式選擇器；尚未選訂單來源時不處理
            case paymentMethodPickerTapped

            /// 使用者選定付款方式
            ///
            /// - Parameter name: 使用者選定的付款方式名稱
            case paymentMethodSelected(String)

            /// 使用者改了某筆費用的數值
            ///
            /// - Parameters:
            ///   - name: 費用名稱，用來定位要改的那一筆
            ///   - value: 新數值；比例費用是百分比 (4.56 代表 4.56%)，固定金額是新台幣金額
            case feeValueChanged(name: String, value: Decimal)

            /// 使用者刪除某筆費用
            ///
            /// - Parameter name: 費用名稱，用來定位要刪的那一筆
            case feeDeleteTapped(String)

            /// 使用者點擊加入費用，開啟費用項目選擇器
            case feeItemPickerTapped

            /// 使用者從尚未加入的費用項目中選定一項
            ///
            /// - Parameter name: 使用者選定的費用項目名稱
            case feeItemSelected(String)
        }
    }

    // MARK: - Body

    /// 報價 reducer
    var body: some ReducerOf<Self> {
        BindingReducer()

        Scope(state: \.rateSource, action: \.rateSource) {
            QuoteRateFeature()
        }

        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
    }
}

// MARK: - Nested Types

extension QuoteFeature {

    /// 報價畫面的選擇器，一次只呈現其中一個
    @Reducer
    enum Destination {

        /// 幣別選擇 sheet
        case currencyPicker

        /// 訂單來源選擇器
        case orderSourcePicker

        /// 付款方式選擇器，只列目前訂單來源接受的付款方式
        case paymentMethodPicker

        /// 費用項目選擇器，只列尚未加入費用清單的費用項目
        case feeItemPicker
    }

    /// 報價試算畫面的 hero 提示種類
    enum HeroMessage: Equatable, Sendable {

        /// 沒有可用匯率資料，無法計算預估獲利
        case rateUnavailable

        /// 顯示預估獲利與預估毛利率
        ///
        /// - Parameters:
        ///   - profitTWD: 預估獲利
        ///   - marginPercent: 預估毛利率
        case estimate(profitTWD: Decimal, marginPercent: Decimal)

        /// 可用比例用盡，算不出建議售價，也不顯示預估獲利與毛利
        case marginTooHigh

        /// 建議售價為零，沒有收款可以估算毛利，不顯示預估
        case noEstimate
    }
}

// MARK: - Equatable

extension QuoteFeature.Destination.State: Equatable {}

// MARK: - Sendable

extension QuoteFeature.Destination.State: Sendable {}

// MARK: - Private Method

private extension QuoteFeature {

    /// 依收到的事件更新報價狀態，並回傳要執行的 Effect
    ///
    /// - Parameters:
    ///   - state: 目前的報價試算狀態，直接就地修改
    ///   - action: 這次收到的報價試算事件
    /// - Returns: 接下來要執行的 Effect，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            state.itemPrice = max(0, state.itemPrice)
            state.foreignDomesticShipping = max(0, state.foreignDomesticShipping)
            state.domesticShippingTWD = max(0, state.domesticShippingTWD)
            state.internationalShippingTWD = max(0, state.internationalShippingTWD)
            state.targetMarginPercent = max(0, state.targetMarginPercent)
            return .none

        case .view(.task):
            return .send(.rateSource(.task))

        case .view(.retryTapped):
            return .send(.rateSource(.refreshRequested))

        case .view(.currencyPickerTapped):
            guard state.destination == nil else {
                return .none
            }
            state.focusedField = nil
            state.destination = .currencyPicker
            return .none

        case .view(.currencySelected(let code)):
            state.destination = nil
            return .send(.rateSource(.currencySelected(code)))

        case .view(.orderSourcePickerTapped):
            guard state.destination == nil else {
                return .none
            }
            state.focusedField = nil
            state.destination = .orderSourcePicker
            return .none

        case .view(.orderSourceSelected(let name)):
            // 選到目前已選的訂單來源不算變更，保留既有的付款方式與費用
            if name != state.orderSource {
                state.selectOrderSource(name)
            }
            state.destination = nil
            return .none

        case .view(.paymentMethodPickerTapped):
            guard state.isPaymentMethodSelectable, state.destination == nil else {
                return .none
            }
            state.focusedField = nil
            state.destination = .paymentMethodPicker
            return .none

        case .view(.paymentMethodSelected(let name)):
            // 選到目前已選的付款方式不算變更，保留既有的費用
            if name != state.paymentMethod {
                state.selectPaymentMethod(name)
            }
            state.destination = nil
            return .none

        case .view(.feeValueChanged(let name, let value)):
            state.changeFeeValue(named: name, to: value)
            return .none

        case .view(.feeDeleteTapped(let name)):
            state.feeEntries.removeAll { $0.name == name }
            if state.focusedField == .feeValue(name: name) {
                state.focusedField = nil
            }
            return .none

        case .view(.feeItemPickerTapped):
            guard state.destination == nil else {
                return .none
            }
            state.focusedField = nil
            state.destination = .feeItemPicker
            return .none

        case .view(.feeItemSelected(let name)):
            state.addFeeItem(named: name)
            state.destination = nil
            return .none

        case .destination, .rateSource:
            return .none
        }
    }
}
