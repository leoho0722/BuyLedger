//
//  QuoteView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import SwiftUI

/// 報價試算工具畫面
struct QuoteView: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時解除 hero 數字的單行限制
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// hero 建議售價字級，隨 Dynamic Type 縮放 (以 `.largeTitle` 為基準)
    @ScaledMetric(relativeTo: .largeTitle) private var heroPriceSize: CGFloat = 40

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<QuoteFeature>

    /// 數值欄位的鍵盤焦點鏡像
    ///
    /// - Note: 實際狀態由 ``QuoteFeature/State/focusedField`` 持有
    @FocusState private var focusedField: QuoteFeature.State.Field?

    // MARK: - Body

    /// 報價試算畫面內容
    var body: some View {
        ScrollView {
            content
                .padding(BLSpacing.large)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .blReadableScrollContent(.form)
        .background(.blBackground)
        .accessibilityIdentifier(BLAccessibilityID.Quote.root)
        .scrollDismissesKeyboard(.interactively)
        .bind($store.focusedField, to: $focusedField)
        .task {
            // 工具狀態隨更多堆疊保留，讀取不隨畫面消失而取消
            store.send(.view(.task))
        }
        .navigationTitle(Text("settings.more.label.quoteCalculator"))
        .toolbar {
            keyboardToolbar
        }
        .sheet(isPresented: isCurrencyPickerPresented) {
            currencyPickerSheet
        }
        .sheet(isPresented: isOrderSourcePickerPresented) {
            orderSourcePickerSheet
        }
        .sheet(isPresented: isPaymentMethodPickerPresented) {
            paymentMethodPickerSheet
        }
        .sheet(isPresented: isFeeItemPickerPresented) {
            feeItemPickerSheet
        }
    }
}

// MARK: - Private Views

private extension QuoteView {

    /// 報價試算畫面主要內容
    var content: some View {
        VStack(alignment: .leading, spacing: BLSpacing.large) {
            QuoteStatusBanner(
                hasAvailableShare: store.hasAvailableShare,
                isLoading: store.rateSource.isLoading,
                onRetry: {
                    store.send(.view(.retryTapped))
                },
                rateUnavailableReason: store.rateSource.rateUnavailableReason,
                targetMarginLimitMessage: store.state.targetMarginLimitMessage(locale: locale)
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Quote.statusBanner)

            QuoteInputsCard(
                domesticShippingTWD: $store.domesticShippingTWD,
                foreignDomesticShipping: $store.foreignDomesticShipping,
                internationalShippingTWD: $store.internationalShippingTWD,
                itemPrice: $store.itemPrice,
                targetMarginPercent: $store.targetMarginPercent,
                currencyCode: store.rateSource.fromCurrency.rawValue,
                focus: $focusedField
            ) {
                store.send(.view(.currencyPickerTapped))
            }

            feesCard

            suggestedHero

            QuoteBreakdownCard(
                costShare: {
                    store.state.costShare(of: $0)
                },
                costTWD: store.displayedTotalCostTWD,
                hasUsableRate: store.rateSource.hasUsableRate,
                items: store.breakdownItems,
                shareUnavailableMessage: store.state.targetMarginLimitMessage(locale: locale)
            )
        }
    }

    /// 訂單來源與付款方式選擇列，以及由它們帶入的費用清單
    var feesCard: some View {
        QuoteFeesCard(
            feeEntries: store.feeEntries,
            feeValue: { name in
                Binding {
                    store.state.feeInputValue(named: name)
                } set: {
                    store.send(.view(.feeValueChanged(name: name, value: $0)))
                }
            },
            focus: $focusedField,
            isPaymentMethodSelectable: store.isPaymentMethodSelectable,
            onFeeAddTapped: {
                store.send(.view(.feeItemPickerTapped))
            },
            onFeeDeleted: {
                store.send(.view(.feeDeleteTapped($0)))
            },
            onOrderSourceTapped: {
                store.send(.view(.orderSourcePickerTapped))
            },
            onPaymentMethodTapped: {
                store.send(.view(.paymentMethodPickerTapped))
            },
            orderSource: store.orderSource,
            paymentMethod: store.paymentMethod
        )
    }

    /// 建議售價 hero 卡
    @ViewBuilder
    var suggestedHero: some View {
        VStack(alignment: .leading, spacing: BLSpacing.extraSmall) {
            Text("quote.calculator.label.suggestedPrice")
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .textCase(.uppercase)

            Text(store.displayedSuggestedTWD, format: .optionalPlaceholder(.twd(locale: locale)))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
                .font(.system(size: heroPriceSize, weight: .bold))
                .monospacedDigit()

            switch store.heroMessage {
            case .rateUnavailable:
                Text("quote.calculator.message.exchangeRateAvailable")
                    .blTextStyle(.footnote)

            case .estimate(let profitTWD, let marginPercent):
                Text(
                    store.state.estimatedProfitMessage(
                        profitTWD: profitTWD,
                        marginPercent: marginPercent,
                        locale: locale
                    )
                )
                .blTextStyle(.footnote)

            case .marginTooHigh:
                Text(store.state.targetMarginLimitMessage(locale: locale))
                    .blTextStyle(.footnote)

            case .noEstimate:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BLSpacing.large)
        .foregroundStyle(.white)
        .blHeroCardBackground()
        .blCardShadow()
        .accessibilityElement(children: .combine)
        .accessibilityValue(
            OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(store.displayedSuggestedTWD)
        )
        .accessibilityIdentifier(BLAccessibilityID.Quote.suggestedPriceValue)
    }

    /// 數字鍵盤的完成按鈕
    var keyboardToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()

            Button {
                store.focusedField = nil
            } label: {
                Image(systemName: "checkmark")
            }
            .accessibilityLabel(Text("common.action.button.done"))
            .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
        }
    }

    /// 幣別選擇 sheet 內容
    var currencyPickerSheet: some View {
        OptionPickerSheet(
            title: "fx.rates.label.selectSourceCurrency",
            options: store.rateSource.availableCurrencyCodes,
            selection: .single(
                selected: store.rateSource.fromCurrency.rawValue,
                onSelect: {
                    store.send(.view(.currencySelected($0)))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.currenciesAvailable",
                description: "orders.edit.message.internetConnectionRequired"
            ),
            labeling: CurrencyDisplayName.optionLabeling(locale: locale),
            isSearchEnabled: true
        )
    }

    /// 訂單來源選擇 sheet 內容，不提供新增
    var orderSourcePickerSheet: some View {
        OptionPickerSheet(
            title: "orders.edit.label.selectOrderSource",
            options: store.orderSourceOptions,
            selection: .single(
                selected: store.orderSource,
                onSelect: {
                    store.send(.view(.orderSourceSelected($0)))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.sources",
                description: "quote.calculator.message.noOrderSources"
            )
        )
    }

    /// 付款方式選擇 sheet 內容，只列目前訂單來源接受的付款方式，不提供新增
    var paymentMethodPickerSheet: some View {
        OptionPickerSheet(
            title: "orders.list.label.selectPaymentMethod",
            options: store.paymentMethodOptions,
            selection: .single(
                selected: store.paymentMethod,
                onSelect: {
                    store.send(.view(.paymentMethodSelected($0)))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.paymentMethods",
                description: "quote.calculator.message.noAcceptedPaymentMethods"
            )
        )
    }

    /// 費用項目選擇 sheet 內容，只列尚未加入費用清單的項目，不提供新增
    var feeItemPickerSheet: some View {
        OptionPickerSheet(
            title: "orders.lookup.label.feeItem",
            options: store.addableFeeItemNames,
            selection: .single(
                selected: "",
                onSelect: {
                    store.send(.view(.feeItemSelected($0)))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.feeItems",
                description: "quote.calculator.message.noAddableFeeItems"
            )
        )
    }
}

// MARK: - Private Method

private extension QuoteView {

    /// 幣別選擇 sheet 的呈現綁定
    var isCurrencyPickerPresented: Binding<Bool> {
        Binding($store.scope(\.destination?.currencyPicker, action: \.destination.currencyPicker))
    }

    /// 訂單來源選擇 sheet 的呈現綁定
    var isOrderSourcePickerPresented: Binding<Bool> {
        Binding(
            $store.scope(\.destination?.orderSourcePicker, action: \.destination.orderSourcePicker)
        )
    }

    /// 付款方式選擇 sheet 的呈現綁定
    var isPaymentMethodPickerPresented: Binding<Bool> {
        Binding(
            $store.scope(
                \.destination?.paymentMethodPicker,
                action: \.destination.paymentMethodPicker
            )
        )
    }

    /// 費用項目選擇 sheet 的呈現綁定
    var isFeeItemPickerPresented: Binding<Bool> {
        Binding($store.scope(\.destination?.feeItemPicker, action: \.destination.feeItemPicker))
    }
}

// MARK: - Preview

/// 組出預覽用的報價試算畫面容器
///
/// - Parameter state: 預覽使用的報價試算狀態
/// - Returns: 包在導覽堆疊內的報價試算畫面
@MainActor private func quotePreview(state: QuoteFeature.State) -> some View {
    NavigationStack {
        QuoteView(
            store: Store(initialState: state) {
                QuoteFeature()
            }
        )
    }
}

#Preview("報價試算可試算") {
    quotePreview(
        state: QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .krw,
                snapshot: FxRateSnapshot.fallback
            ),
            itemPrice: 1_000,
            targetMarginPercent: 25
        )
    )
}

#Preview("報價試算匯率不可用") {
    let unavailableSnapshot = FxRateSnapshot(
        date: Date(timeIntervalSince1970: 0),
        base: .twd,
        rates: [.twd: 1]
    )

    return quotePreview(
        state: QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: unavailableSnapshot)
        )
    )
}

#Preview("報價試算毛利 100%") {
    quotePreview(
        state: QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .krw,
                snapshot: FxRateSnapshot.fallback
            ),
            itemPrice: 1_000,
            targetMarginPercent: 100
        )
    )
}

#Preview("報價試算含訂單來源與費用") {
    quotePreview(
        state: QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            domesticShippingTWD: 60,
            targetMarginPercent: 30,
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            feeEntries: [
                OrderFeeEntry(
                    name: "金流手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: 0.0275,
                    origin: .paymentMethod
                ),
                OrderFeeEntry(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: 30,
                    origin: .other
                ),
            ]
        )
    )
}
