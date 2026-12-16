//
//  QuoteFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/2.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `QuoteFeature` 的單元測試，涵蓋輸入欄綁定、沒有費用時的建議售價、幣別切換、匯率重試與畫面狀態
struct QuoteFeatureTests {

    // MARK: - Properties

    /// 供計算測試使用的固定匯率快照：1 韓元折 8 元、1 日圓折 5 元
    private static let fixedSnapshot = FxRateSnapshot(
        date: Date(timeIntervalSince1970: 123),
        base: .twd,
        rates: [
            .twd: 1,
            .jpy: Decimal(sign: .plus, exponent: -1, significand: 2),
            .krw: Decimal(sign: .plus, exponent: -3, significand: 125),
        ]
    )

    /// 依畫面順序逐一驗證的六個欄位焦點，最後一個是費用清單內的費用數值欄
    private static let focusFields: [QuoteFeature.State.Field] = [
        .itemPrice,
        .foreignDomesticShipping,
        .domesticShippingTWD,
        .internationalShippingTWD,
        .targetMarginPercent,
        .feeValue(name: "平台手續費"),
    ]

    /// 以國外刷卡支付金額計算的 2% 刷卡手續費，供小計測試共用
    private let foreignCardFeeEntry = OrderFeeEntry(
        feeItem: .fixture(name: "刷卡手續費", rateBase: .foreignCardPayment),
        value: Decimal.literal("0.02"),
        origin: .other
    )

    /// 驗證未帶參數建立 State 時，來源幣別預設為韓元，所有金額與目標輸入都是零，沒有選訂單來源與付款方式，主檔沒有項目時費用清單為空
    @Test
    @MainActor
    func init_未帶參數_來源幣別為韓元且輸入皆為零() async {
        await LookupCatalog.withIsolatedStorage {
            // Given

            // When
            let state = QuoteFeature.State()

            // Then
            #expect(state.rateSource.fromCurrency == .krw)
            #expect(state.itemPrice == 0)
            #expect(state.foreignDomesticShipping == 0)
            #expect(state.domesticShippingTWD == 0)
            #expect(state.internationalShippingTWD == 0)
            #expect(state.targetMarginPercent == 0)
            #expect(state.orderSource == "")
            #expect(state.paymentMethod == "")
            #expect(state.feeEntries == [])
            #expect(state.focusedField == nil)
        }
    }

    /// 驗證每個欄位以綁定動作取得焦點時，只更新焦點而不改金額或目標毛利
    ///
    /// - Parameter field: 這次取得焦點的欄位
    @Test(arguments: Self.focusFields)
    @MainActor
    func binding_逐欄取得焦點_只更新焦點並保留金額(field: QuoteFeature.State.Field) async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                itemPrice: 2500,
                foreignDomesticShipping: 30,
                domesticShippingTWD: 40,
                internationalShippingTWD: 100,
                targetMarginPercent: 25
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.focusedField, field) {
            $0.focusedField = field
        }

        // Then
        #expect(store.state.focusedField == field)
        #expect(store.state.itemPrice == 2500)
        #expect(store.state.foreignDomesticShipping == 30)
        #expect(store.state.domesticShippingTWD == 40)
        #expect(store.state.internationalShippingTWD == 100)
        #expect(store.state.targetMarginPercent == 25)
    }

    /// 驗證本金已有焦點時，綁定動作可直接改為來源國當地運費，兩欄金額都不改變
    @Test
    @MainActor
    func binding_本金直接切到當地運費_更新焦點且保留兩欄金額() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                itemPrice: 2500,
                foreignDomesticShipping: 30,
                focusedField: .itemPrice
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.focusedField, .foreignDomesticShipping) {
            $0.focusedField = .foreignDomesticShipping
        }

        // Then
        #expect(store.state.focusedField == .foreignDomesticShipping)
        #expect(store.state.itemPrice == 2500)
        #expect(store.state.foreignDomesticShipping == 30)
    }

    /// 驗證每個欄位聚焦時，完成鍵送出的綁定動作寫入缺值會清除焦點且保留金額
    ///
    /// - Parameter field: 點完成鍵之前持有焦點的欄位
    @Test(arguments: Self.focusFields)
    @MainActor
    func binding_完成鍵解除逐欄焦點_焦點為缺值且金額保留(field: QuoteFeature.State.Field) async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                itemPrice: 2500,
                foreignDomesticShipping: 30,
                focusedField: field
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.focusedField, nil) {
            $0.focusedField = nil
        }

        // Then
        #expect(store.state.focusedField == nil)
        #expect(store.state.itemPrice == 2500)
        #expect(store.state.foreignDomesticShipping == 30)
    }

    /// 驗證輸入本金時不會清除或移動目前的來源國當地運費焦點
    @Test
    @MainActor
    func binding_修改其他數值欄位_保留原有焦點() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                itemPrice: 2500,
                foreignDomesticShipping: 30,
                focusedField: .foreignDomesticShipping
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.itemPrice, 1000) {
            $0.itemPrice = 1000
        }

        // Then
        #expect(store.state.focusedField == .foreignDomesticShipping)
        #expect(store.state.itemPrice == 1000)
        #expect(store.state.foreignDomesticShipping == 30)
    }

    /// 驗證刪除正持有鍵盤焦點的費用時，焦點一併清除，避免焦點停在已不存在的費用數值欄
    @Test
    @MainActor
    func feeDeleteTapped_刪除持有焦點的費用_清除焦點() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                feeEntries: [.fixture(name: "平台手續費"), .fixture(name: "包材費")],
                focusedField: .feeValue(name: "平台手續費")
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.feeDeleteTapped("平台手續費"))) {
            $0.feeEntries = [.fixture(name: "包材費")]
            $0.focusedField = nil
        }

        // Then
        #expect(store.state.focusedField == nil)
    }

    /// 驗證刪除的費用不是目前持有焦點的欄位時，焦點維持原樣
    @Test
    @MainActor
    func feeDeleteTapped_刪除其他費用_保留原有焦點() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                feeEntries: [.fixture(name: "平台手續費"), .fixture(name: "包材費")],
                focusedField: .feeValue(name: "包材費")
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.feeDeleteTapped("平台手續費"))) {
            $0.feeEntries = [.fixture(name: "包材費")]
        }

        // Then
        #expect(store.state.focusedField == .feeValue(name: "包材費"))
    }

    /// 驗證商品價格為 100,000 韓元且匯率為每韓元 8 元時，折算商品金額為 800,000 元
    @Test
    func itemTWD_含韓圓匯率_折算商品金額() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: Self.fixedSnapshot),
            itemPrice: 100_000
        )

        // When
        let itemTWD = state.itemTWD

        // Then
        #expect(itemTWD == 800_000)
    }

    /// 驗證來源國當地運費為 5,000 韓元且匯率為每韓元 8 元時，折算為 40,000 元
    @Test
    func foreignDomesticTWD_含韓圓匯率_折算來源國當地運費() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: Self.fixedSnapshot),
            foreignDomesticShipping: 5_000
        )

        // When
        let foreignDomesticTWD = state.foreignDomesticTWD

        // Then
        #expect(foreignDomesticTWD == 40_000)
    }

    /// 驗證來源為韓元且匯率為每韓元 8 元時，商品折算 800,000 元加上 2% 的國外刷卡基準費用 16,000 元，小計為 816,000 元
    @Test
    func subtotalTWD_含來源幣別匯率與國外刷卡基準費用_加總小計() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: Self.fixedSnapshot),
            itemPrice: 100_000,
            feeEntries: [foreignCardFeeEntry]
        )

        // When
        let subtotalTWD = state.subtotalTWD

        // Then
        #expect(subtotalTWD == 816_000)
    }

    /// 驗證來源國當地運費併入國外刷卡支付金額：商品 800,000 元與當地運費 40,000 元合計 840,000 元，2% 為 16,800 元，小計 856,800 元
    @Test
    func subtotalTWD_含來源國當地運費_併入國外刷卡支付金額() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: Self.fixedSnapshot),
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            feeEntries: [foreignCardFeeEntry]
        )

        // When
        let subtotalTWD = state.subtotalTWD

        // Then
        #expect(subtotalTWD == 856_800)
    }

    /// 驗證沒有匯率快照時，小計只保留以新台幣輸入的國際運費 180 元，國外刷卡基準費用因基準為零而為零
    @Test
    func subtotalTWD_沒有匯率快照_只保留新台幣輸入的運費() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw),
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            internationalShippingTWD: 180,
            feeEntries: [foreignCardFeeEntry]
        )

        // When
        let subtotalTWD = state.subtotalTWD

        // Then
        #expect(subtotalTWD == 180)
    }

    /// 驗證來源為韓元但沒有匯率快照時，商品金額無法折算而回傳零
    @Test
    func itemTWD_沒有匯率快照_折算為零() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw),
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            internationalShippingTWD: 180
        )

        // When
        let value = state.itemTWD

        // Then
        #expect(value == 0)
    }

    /// 驗證來源為韓元但沒有匯率快照時，來源國當地運費無法折算而回傳零
    @Test
    func foreignDomesticTWD_沒有匯率快照_折算為零() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw),
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            internationalShippingTWD: 180
        )

        // When
        let value = state.foreignDomesticTWD

        // Then
        #expect(value == 0)
    }

    /// 驗證沒有費用、小計為 100 元且目標毛利為 25% 時，建議售價無條件進位到十元
    @Test
    func suggestedTWD_成本除以目標毛利_無條件進位到十元() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 100,
            targetMarginPercent: 25
        )

        // When
        let suggestedTWD = state.suggestedTWD

        // Then
        // 小計 100 ÷ (1 − 0.25) = 133.33，無條件進位到 140
        #expect(suggestedTWD == 140)
    }

    /// 驗證沒有費用且目標毛利為 25% 時，以建議售價 140 元扣除成本 100 元，預估獲利為 40 元
    @Test
    func estimatedProfitTWD_目標毛利為四分之一_回傳建議售價減成本() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 100,
            targetMarginPercent: 25
        )

        // When
        let estimatedProfitTWD = state.estimatedProfitTWD

        // Then
        #expect(estimatedProfitTWD == 40)
    }

    /// 驗證來源幣別由韓元切換為新台幣時，商品金額以 1:1 折算，新台幣金額與輸入值相同
    @Test
    @MainActor
    func currencySelected_切換來源幣別_重算商品新台幣金額() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                rateSource: QuoteRateFeature.State(snapshot: Self.fixedSnapshot),
                itemPrice: 150_000
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.currencySelected("TWD")))

        // Then
        await store.receive(\.rateSource.currencySelected) {
            $0.rateSource.fromCurrency = .twd
        }
        #expect(store.state.itemTWD == 150_000)
    }

    /// 驗證目標毛利由 10% 改為 50% 時，建議售價依新比例重算為 2000
    @Test
    @MainActor
    func binding_目標毛利改變_更新建議售價() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                rateSource: QuoteRateFeature.State(fromCurrency: .twd),
                itemPrice: 1_000,
                targetMarginPercent: 10
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.targetMarginPercent, 50) {
            $0.targetMarginPercent = 50
        }

        // Then
        #expect(store.state.suggestedTWD == 2_000)
    }

    /// 驗證商品金額輸入負數時，金額夾限為零，不保留負值
    @Test
    @MainActor
    func binding_輸入負數金額_夾限為零() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                rateSource: QuoteRateFeature.State(fromCurrency: .twd),
                itemPrice: 500,
                targetMarginPercent: 30
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.itemPrice, -100) {
            $0.itemPrice = 0
        }

        // Then
        #expect(store.state.itemPrice == 0)
    }

    /// 驗證國內運費輸入負數時，金額夾限為零，其他金額不變
    @Test
    @MainActor
    func binding_國內運費輸入負數_夾限為零() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                rateSource: QuoteRateFeature.State(fromCurrency: .twd),
                itemPrice: 500,
                domesticShippingTWD: 60,
                targetMarginPercent: 30
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.domesticShippingTWD, -20) {
            $0.domesticShippingTWD = 0
        }

        // Then
        #expect(store.state.domesticShippingTWD == 0)
        #expect(store.state.itemPrice == 500)
    }

    /// 驗證沒有選擇器呈現時點選來源幣別按鈕，`destination` 改為 `.currencyPicker`，並收起數字鍵盤避免鍵盤蓋住選擇器
    @Test
    @MainActor
    func currencyPickerTapped_沒有選擇器呈現_開啟幣別選擇器並收起鍵盤() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.currencyPickerTapped)) {
            $0.focusedField = nil
            $0.destination = .currencyPicker
        }

        // Then
        #expect(store.state.destination == .currencyPicker)
    }

    /// 驗證幣別選擇器開啟中選取 TWD 時，先清除 `destination` 以關閉選擇器，再把來源幣別改為 TWD
    @Test
    @MainActor
    func currencySelected_選擇器開啟中_關閉選擇器並更新幣別() async {
        // Given
        var initialState = QuoteFeature.State(feeEntries: [])
        initialState.destination = .currencyPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.currencySelected("TWD"))) {
            $0.destination = nil
        }

        // Then
        await store.receive(\.rateSource.currencySelected) {
            $0.rateSource.fromCurrency = .twd
        }
        #expect(store.state.destination == nil)
    }

    /// 驗證沒有以收款計算的費用時，目標毛利低於 100% 提供建議售價，達到或超過 100% 不提供
    ///
    /// - Parameter scenario: 要設定的目標毛利 (%) 與預期是否提供建議售價
    @Test(arguments: [
        MarginThresholdScenario(targetMarginPercent: 99, hasSuggestedPrice: true),
        MarginThresholdScenario(targetMarginPercent: 100, hasSuggestedPrice: false),
        MarginThresholdScenario(targetMarginPercent: 150, hasSuggestedPrice: false),
    ])
    @MainActor
    func binding_目標毛利在百分之百前後_依門檻決定是否提供建議售價(scenario: MarginThresholdScenario) async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                rateSource: QuoteRateFeature.State(fromCurrency: .twd),
                itemPrice: 1_000,
                targetMarginPercent: 50
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.targetMarginPercent, Decimal(scenario.targetMarginPercent)) {
            $0.targetMarginPercent = Decimal(scenario.targetMarginPercent)
        }

        // Then
        #expect((store.state.suggestedTWD != nil) == scenario.hasSuggestedPrice)
    }

    /// 驗證匯率載入失敗後按重試，以新台幣為基準重新抓取匯率，成功後恢復可用並清除錯誤訊息
    @Test
    @MainActor
    func retryTapped_匯率載入失敗_恢復可用匯率() async {
        // Given
        var initialState = QuoteFeature.State()
        initialState.rateSource.errorMessage = "quote.calculator.message.networkErrorOccurred"
        let fetchedBases = LockIsolated<[CurrencyCode]>([])
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        } withDependencies: {
            $0.exchangeRateService.fetchLatest = { base in
                fetchedBases.withValue {
                    $0.append(base)
                }
                return Self.fixedSnapshot
            }
        }

        // When
        await store.send(.view(.retryTapped))

        // Then
        await store.receive(\.rateSource.refreshRequested) {
            $0.rateSource.isLoading = true
            $0.rateSource.errorMessage = nil
        }
        await store.receive(\.rateSource.ratesResponse.success) {
            $0.rateSource.isLoading = false
            $0.rateSource.snapshot = Self.fixedSnapshot
        }
        #expect(store.state.rateSource.hasUsableRate)
        #expect(store.state.rateSource.rateUnavailableReason == nil)
        #expect(fetchedBases.value == [.twd])
    }

    /// 驗證匯率載入中時，不可用原因為 `nil`，畫面不顯示提示
    @Test
    func rateUnavailableReason_匯率載入中_不顯示不可用原因() {
        // Given
        let state = QuoteFeature.State(rateSource: QuoteRateFeature.State(isLoading: true))

        // When
        let reason = state.rateSource.rateUnavailableReason

        // Then
        #expect(reason == nil)
    }

    /// 驗證來源為韓元且已有可用匯率時，不可用原因為 `nil`
    @Test
    func rateUnavailableReason_已有可用匯率_不顯示不可用原因() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: Self.fixedSnapshot)
        )

        // When
        let reason = state.rateSource.rateUnavailableReason

        // Then
        #expect(reason == nil)
    }

    /// 驗證快照缺少所選幣別匯率且沒有錯誤訊息時，不可用原因回傳通用的匯率說明文案
    @Test
    func rateUnavailableReason_沒有匯率與錯誤訊息_顯示通用說明() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .krw,
                snapshot: FxRateSnapshot(
                    date: Date(timeIntervalSince1970: 0),
                    base: .usd,
                    rates: [:]
                )
            )
        )

        // When
        let reason = state.rateSource.rateUnavailableReason

        // Then
        #expect(reason == "quote.calculator.message.exchangeRateAvailable")
    }

    /// 驗證匯率載入中再按重試時，狀態不變且不重複呼叫匯率服務
    ///
    /// - Note: 若重送請求，`ExchangeRateService.testValue` 的 `unimplemented` 會讓測試失敗
    @Test
    @MainActor
    func retryTapped_匯率載入中_不重複送出請求() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(rateSource: QuoteRateFeature.State(isLoading: true))
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.retryTapped))

        // Then
        await store.receive(\.rateSource.refreshRequested)
    }

    /// 驗證匯率可用且目標毛利為 25% 時，成本 1,500 元的畫面建議售價為 2,000 元
    @Test
    func displayedSuggestedTWD_匯率可用且毛利可達_顯示建議售價() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_500,
            targetMarginPercent: 25
        )

        // When
        let displayedSuggestedTWD = state.displayedSuggestedTWD

        // Then
        #expect(displayedSuggestedTWD == 2_000)
    }

    /// 驗證匯率可用且目標毛利為 25% 時，預估結果包含獲利 500 元與毛利率 25%
    @Test
    func heroMessage_匯率可用且毛利可達_顯示預估獲利() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_500,
            targetMarginPercent: 25
        )

        // When
        let heroMessage = state.heroMessage

        // Then
        #expect(heroMessage == .estimate(profitTWD: 500, marginPercent: 25))
    }

    /// 驗證來源為韓元但沒有可用匯率時，畫面不顯示建議售價
    @Test
    func displayedSuggestedTWD_沒有可用匯率_隱藏建議售價() {
        // Given
        let state = QuoteFeature.State(rateSource: QuoteRateFeature.State(fromCurrency: .krw))

        // When
        let displayedSuggestedTWD = state.displayedSuggestedTWD

        // Then
        #expect(displayedSuggestedTWD == nil)
    }

    /// 驗證來源為韓元但沒有可用匯率時，預估結果顯示匯率不可用的提示
    @Test
    func heroMessage_沒有可用匯率_提示匯率不可用() {
        // Given
        let state = QuoteFeature.State(rateSource: QuoteRateFeature.State(fromCurrency: .krw))

        // When
        let heroMessage = state.heroMessage

        // Then
        #expect(heroMessage == .rateUnavailable)
    }

    /// 驗證目標毛利達 100% 時，畫面不顯示建議售價
    @Test
    func displayedSuggestedTWD_目標毛利達百分之百_隱藏建議售價() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            targetMarginPercent: 100
        )

        // When
        let displayedSuggestedTWD = state.displayedSuggestedTWD

        // Then
        #expect(displayedSuggestedTWD == nil)
    }

    /// 驗證目標毛利達 100% 而無法提供建議售價時，預估結果顯示毛利過高的提示
    @Test
    func heroMessage_目標毛利達百分之百_提示毛利過高() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            targetMarginPercent: 100
        )

        // When
        let heroMessage = state.heroMessage

        // Then
        #expect(heroMessage == .marginTooHigh)
    }

    /// 驗證商品價格為零時，畫面的建議售價顯示為 0，不隱藏
    @Test
    func displayedSuggestedTWD_商品價格為零_顯示零元售價() {
        // Given
        let state = QuoteFeature.State(rateSource: QuoteRateFeature.State(fromCurrency: .twd))

        // When
        let displayedSuggestedTWD = state.displayedSuggestedTWD

        // Then
        #expect(displayedSuggestedTWD == 0)
    }

    /// 驗證商品價格為零時沒有收款可以估算毛利率，hero 卡不顯示估算，也不誤報成目標毛利過高
    ///
    /// 這時可用比例仍是 100%，建議售價為 0 元，算不出毛利率只因為售價為零
    @Test
    func heroMessage_商品價格為零_不顯示估算() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            feeEntries: []
        )

        // When
        let message = state.heroMessage

        // Then
        #expect(message == .noEstimate)
    }

    /// 驗證已有匯率快照時，`task` 只載入幣別清單，不重新抓取匯率，快照維持原樣
    @Test
    @MainActor
    func task_已有匯率快照_只載入幣別清單() async {
        // Given
        let initialState = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(snapshot: Self.fixedSnapshot)
        )
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                [.usd, .jpy]
            }
        }

        // When
        await store.send(.view(.task))

        // Then
        await store.receive(\.rateSource.task)
        await store.receive(\.rateSource.currencyCodesResponse.success) {
            $0.rateSource.availableCurrencies = [.jpy, .krw, .usd]
        }
    }

    /// 驗證重試時匯率連線失敗，載入狀態結束，錯誤訊息改為網路異常的說明
    @Test
    @MainActor
    func retryTapped_匯率連線失敗_顯示網路異常訊息() async {
        // Given
        let failingFetchLatest: ExchangeRateService.FetchLatest = { _ throws(APIError) in
            throw .transport(
                underlying: TestErrors.makeUnderlyingError(message: "network unavailable")
            )
        }
        let store = TestStore(initialState: QuoteFeature.State()) {
            QuoteFeature()
        } withDependencies: {
            $0.exchangeRateService.fetchLatest = failingFetchLatest
        }

        // When
        await store.send(.view(.retryTapped))

        // Then
        await store.receive(\.rateSource.refreshRequested) {
            $0.rateSource.isLoading = true
        }
        await store.receive(\.rateSource.ratesResponse.failure) {
            $0.rateSource.isLoading = false
            $0.rateSource.errorMessage = "quote.calculator.message.networkErrorOccurred"
        }
    }
}

// MARK: - Nested Types

extension QuoteFeatureTests {

    /// 百分之百門檻測試的參數案例，帶入目標毛利與預期是否提供建議售價
    struct MarginThresholdScenario: Sendable {

        /// 要設定的目標毛利 (%)
        let targetMarginPercent: Int

        /// 預期是否提供建議售價
        let hasSuggestedPrice: Bool
    }
}
