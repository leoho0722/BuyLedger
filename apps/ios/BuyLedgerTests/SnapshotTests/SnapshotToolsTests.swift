//
//  SnapshotToolsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `QuoteView` 與 `FxView` 的快照測試，涵蓋試算報價與匯率工具畫面
///
/// - Note: 以固定的值建立畫面，不建立共用 Store
@MainActor
struct SnapshotToolsTests {

    /// 驗證報價試算填入非零的商品價格與目標毛利時，建議售價卡片與成本拆解都顯示實際數字，不是破折號，畫面符合基準圖
    @Test
    func quoteView_非零試算輸入_顯示成本與建議售價() {
        // Given
        let viewState = makeForeignQuote()

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算在最大輔助字級時輸入列改為堆疊排列，畫面符合基準圖
    @Test
    func quoteView_最大輔助字級_輸入列堆疊排列() {
        // Given
        let viewState = makeForeignQuote()

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: content-truthfulness / Quote shows an empty state without a usable rate
    /// 驗證匯率資料裡沒有所選幣別 (韓圓) 的匯率時，報價頁顯示錯誤狀態，畫面符合基準圖
    @Test
    func quoteView_沒有可用匯率_顯示錯誤狀態() {
        // Given
        let viewState = QuoteViewState.makeSample(
            rateStatus: .unavailable(reason: "quote.calculator.message.exchangeRateAvailable"),
            fromCurrencyCode: "KRW",
            estimate: .rateUnavailable
        )

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算選了訂單來源與付款方式並帶入兩筆費用時，費用卡列出選擇列與費用列，成本拆解逐項列出國內運費與費用，畫面符合基準圖
    @Test
    func quoteView_含訂單來源付款方式與兩筆費用_顯示費用卡與逐項拆解() {
        // Given
        let viewState = makeQuoteWithFees()

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算在輔助字級 3 時，費用列與選擇列改為上下堆疊排列，畫面符合基準圖
    @Test
    func quoteView_輔助字級三含費用_費用列與選擇列堆疊排列() {
        // Given
        let viewState = makeQuoteWithFees()

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility3)
            .frame(width: 393, height: 3600)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算的可用比例用盡時，成本拆解卡改顯示無法拆解的說明，不列任何金額，畫面符合基準圖
    @Test
    func quoteView_可用比例用盡_成本拆解卡顯示說明() {
        // Given
        let viewState = QuoteViewState.makeSample(
            itemPrice: 1_000,
            targetMarginPercent: 98,
            rateStatus: .loading,
            fromCurrencyCode: "TWD",
            fees: [
                QuoteFeeItem(
                    name: "金流手續費",
                    calculation: .rate,
                    value: Decimal.literal("2.75")
                ),
            ],
            estimate: .shareUnavailable
        )

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證匯率工具已有匯率資料時顯示匯率的來源與時間，畫面符合基準圖
    @Test
    func fxView_已載入匯率快照_顯示來源與時間() {
        // Given
        let viewState = makeLoadedRates()

        // When
        let view = fxView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: backend-client-access / The response names no provider
    /// 驗證後端沒有提供來源時只顯示匯率的時間，沒有任何供應商名稱，畫面符合基準圖
    ///
    /// - Parameter colorScheme: 淺色或深色外觀
    @Test(arguments: [ColorScheme.light, .dark])
    func fxView_沒有來源名稱_只顯示時間(colorScheme: ColorScheme) {
        // Given
        let viewState = makeLoadedRates(source: nil)

        // When
        let view = fxView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, colorScheme)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                traits: UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
            ),
            named: colorScheme == .dark ? "dark" : "light"
        )
    }

    /// 驗證匯率工具載入失敗時顯示錯誤橫幅與重試鍵，畫面符合基準圖
    @Test
    func fxView_匯率載入失敗_顯示錯誤橫幅與重試鍵() {
        // Given
        let viewState = FxViewState(
            amount: 150_000,
            fromCurrencyCode: "KRW",
            rate: nil,
            convertedTWD: nil,
            isConversionOutOfRange: false,
            isLoading: false,
            loadFailureMessage: "fx.rates.message.networkErrorOccurred",
            rateDate: nil,
            rateSource: nil,
            listedRates: ["KRW", "JPY", "USD", "CNY"].map {
                FxRateRow(currencyCode: $0, rate: nil)
            },
            availableCurrencyCodes: ["KRW"],
            isCurrencyPickerPresented: false
        )

        // When
        let view = fxView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，費用卡、建議售價與成本拆解的文字都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的內容改為上下排列，加高畫面露出完整內容
    /// - Note: 最大字級的建議售價比卡片寬，看得出縮小後仍是完整的一行
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("報價試算的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func quoteView_不同外觀與字級_文字都看得到(variant: AppearanceVariant) {
        // Given
        let viewState = variant == .largestText
            ? makeQuoteWithFees(
                itemPrice: 70_000_000,
                feeScale: 700,
                suggestedPrice: 104_286_989
            )
            : makeQuoteWithFees()

        // When
        let view = quoteView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.quoteHeight)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.rawValue
        )
    }

    /// 驗證深色外觀與最大字級時，換算卡片、快速金額與匯率列表的文字都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的內容改為上下排列，加高畫面露出完整內容
    /// - Note: 最大字級的換算結果比卡片寬，看得出縮小後仍是完整的一行；來源名稱較長，看得出換行後的內容
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("匯率工具的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func fxView_不同外觀與字級_文字都看得到(variant: AppearanceVariant) {
        // Given
        let viewState = variant == .largestText
            ? makeLoadedRates(
                amount: 12_345_678,
                currencyCode: "USD",
                rate: .literal("32.45"),
                source: "Example Exchange Rates International"
            )
            : makeLoadedRates()

        // When
        let view = fxView(viewState)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.fxHeight)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.rawValue
        )
    }
}

// MARK: - Nested Types

extension SnapshotToolsTests {

    /// 工具畫面要驗證的外觀與字級
    enum AppearanceVariant: String, CaseIterable, Sendable {

        /// 深色外觀，字級不變
        case dark

        /// 支援範圍內最大的字級 (AX3)，淺色外觀
        case largestText

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .largestText ? .accessibility3 : .large
        }

        /// 看得到報價試算完整內容的高度
        var quoteHeight: CGFloat {
            self == .largestText ? 3_000 : 1_800
        }

        /// 看得到匯率工具完整內容的高度
        var fxHeight: CGFloat {
            self == .largestText ? 2_200 : 900
        }
    }
}

// MARK: - Private Method

private extension SnapshotToolsTests {

    /// 以固定內容建立報價畫面，送出意圖沒有作用
    ///
    /// - Parameter viewState: 畫面顯示的固定內容
    /// - Returns: 報價畫面
    func quoteView(_ viewState: QuoteViewState) -> QuoteView {
        QuoteView(host: QuoteStoreFactory.Handle(fixed: viewState).host, send: { _ in })
    }

    /// 以固定內容建立匯率工具畫面，送出意圖沒有作用
    ///
    /// - Parameter viewState: 畫面顯示的固定內容
    /// - Returns: 匯率工具畫面
    func fxView(_ viewState: FxViewState) -> FxView {
        FxView(host: FxStoreFactory.Handle(fixed: viewState).host, send: { _ in })
    }

    /// 匯率已載入、含一筆沒有匯率幣別的匯率工具內容
    ///
    /// - Parameters:
    ///   - amount: 要換算的金額，預設換算為 3,420 元
    ///   - currencyCode: 來源幣別，預設是韓圓
    ///   - rate: 來源幣別對新台幣的匯率，預設每韓圓 0.0228 元
    ///   - source: 匯率供應商的顯示名稱，`nil` 代表後端沒有提供
    /// - Returns: 顯示換算結果的匯率工具內容
    func makeLoadedRates(
        amount: Decimal = 150_000,
        currencyCode: String = "KRW",
        rate: Decimal = .literal("0.0228"),
        source: String? = "Example Rates"
    ) -> FxViewState {
        FxViewState(
            amount: amount,
            fromCurrencyCode: currencyCode,
            rate: rate,
            convertedTWD: amount * rate,
            isConversionOutOfRange: false,
            isLoading: false,
            loadFailureMessage: nil,
            rateDate: Date(timeIntervalSince1970: 0),
            rateSource: source,
            listedRates: [
                FxRateRow(currencyCode: "KRW", rate: .literal("0.0228")),
                FxRateRow(currencyCode: "JPY", rate: Decimal.literal("0.2105")),
                FxRateRow(currencyCode: "USD", rate: Decimal.literal("32.45")),
                FxRateRow(currencyCode: "CNY", rate: nil),
            ],
            availableCurrencyCodes: [currencyCode],
            isCurrencyPickerPresented: false
        )
    }

    /// 韓圓商品含當地與國際運費、目標毛利 25% 的報價，每韓圓 0.0228 元
    ///
    /// - Returns: 匯率可用、沒有費用也沒選訂單來源的報價內容
    func makeForeignQuote() -> QuoteViewState {
        .makeSample(
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            internationalShippingTWD: 180,
            targetMarginPercent: 25,
            rateStatus: .usable,
            fromCurrencyCode: "KRW",
            estimate: .available(
                QuotePriceResult(
                    suggestedTWD: 3_440,
                    profit: QuotePriceResult.Profit(
                        amountTWD: 866,
                        marginPercent: Decimal.literal("25.174418604651162790697674418604651163")
                    ),
                    breakdownItems: makeBreakdownItems(
                        itemCost: 2_280,
                        domesticShipping: 0,
                        internationalShipping: 180,
                        foreignDomesticShipping: 114,
                        fees: [],
                        totalCost: 2_574
                    ),
                    totalCostTWD: 2_574
                )
            )
        )
    }

    /// 選了訂單來源與付款方式、帶入包材費與 2.75% 金流手續費的報價，匯率仍在載入
    ///
    /// - Parameters:
    ///   - itemPrice: 商品定價，預設 1,000 元
    ///   - feeScale: 運費與包材費同乘的倍數，預設不放大
    ///   - suggestedPrice: 建議售價，預設 1,770 元
    /// - Returns: 含國內運費、國際運費、30% 目標毛利與兩筆費用的報價內容
    func makeQuoteWithFees(
        itemPrice: Decimal = 1_000,
        feeScale: Decimal = 1,
        suggestedPrice: Decimal = 1_770
    ) -> QuoteViewState {
        let paymentFee = suggestedPrice * .literal("0.0275")
        let totalCost = itemPrice + 190 * feeScale + paymentFee
        return .makeSample(
            itemPrice: itemPrice,
            domesticShippingTWD: 60 * feeScale,
            internationalShippingTWD: 100 * feeScale,
            targetMarginPercent: 30,
            rateStatus: .loading,
            fromCurrencyCode: "TWD",
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            fees: [
                QuoteFeeItem(name: "包材費", calculation: .fixedAmount, value: 30 * feeScale),
                QuoteFeeItem(
                    name: "金流手續費",
                    calculation: .rate,
                    value: Decimal.literal("2.75")
                ),
            ],
            estimate: .available(
                QuotePriceResult(
                    suggestedTWD: suggestedPrice,
                    profit: QuotePriceResult.Profit(
                        amountTWD: suggestedPrice - totalCost,
                        marginPercent: (suggestedPrice - totalCost) / suggestedPrice * 100
                    ),
                    breakdownItems: makeBreakdownItems(
                        itemCost: itemPrice,
                        domesticShipping: 60 * feeScale,
                        internationalShipping: 100 * feeScale,
                        foreignDomesticShipping: 0,
                        fees: [("包材費", 30 * feeScale), ("金流手續費", paymentFee)],
                        totalCost: totalCost
                    ),
                    totalCostTWD: totalCost
                )
            )
        )
    }

    /// 依畫面順序組出成本明細，費用依序使用橘、粉紅、黃
    ///
    /// - Parameters:
    ///   - itemCost: 商品金額
    ///   - domesticShipping: 國內運費
    ///   - internationalShipping: 國際運費
    ///   - foreignDomesticShipping: 來源國當地運費
    ///   - fees: 各筆費用的名稱與金額
    ///   - totalCost: 總成本，用來計算長條的比例
    /// - Returns: 四個固定區塊接著各筆費用
    func makeBreakdownItems(
        itemCost: Decimal,
        domesticShipping: Decimal,
        internationalShipping: Decimal,
        foreignDomesticShipping: Decimal,
        fees: [(name: String, amount: Decimal)],
        totalCost: Decimal
    ) -> [QuoteBreakdownItem] {
        let share: (Decimal) -> Double = { amount in
            NSDecimalNumber(decimal: amount / totalCost).doubleValue
        }
        let fixedItems = [
            QuoteBreakdownItem(
                id: "itemCost",
                title: .catalog("orders.detail.label.itemCost"),
                value: itemCost,
                share: share(itemCost),
                tone: .accent
            ),
            QuoteBreakdownItem(
                id: "domesticShipping",
                title: .catalog("quote.calculator.label.domesticShipping"),
                value: domesticShipping,
                share: share(domesticShipping),
                tone: .indigo
            ),
            QuoteBreakdownItem(
                id: "internationalShipping",
                title: .catalog("orders.detail.label.internationalShipping"),
                value: internationalShipping,
                share: share(internationalShipping),
                tone: .purple
            ),
            QuoteBreakdownItem(
                id: "foreignDomesticShipping",
                title: .catalog("quote.calculator.label.localShipping"),
                value: foreignDomesticShipping,
                share: share(foreignDomesticShipping),
                tone: .teal
            ),
        ]
        let feeItems = fees.enumerated().map { index, fee in
            QuoteBreakdownItem(
                id: "fee:\(fee.name)",
                title: .verbatim(fee.name),
                value: fee.amount,
                share: share(fee.amount),
                tone: .feeTone(at: index)
            )
        }
        return fixedItems + feeItems
    }
}
