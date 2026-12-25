//
//  QuoteView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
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

    /// 數值欄位的鍵盤焦點鏡像
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: QuoteViewState.FocusedField?

    /// 報價頁共用 Store 的宿主，提供畫面的值、焦點與輸入欄的綁定
    let host: QuoteStoreFactory.Host

    /// 把使用者的操作交給報價頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.quote.QuoteIntent) -> Void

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
        .sharedFocus($focusedField, host: host)
        .task {
            // Store 隨更多堆疊保留，讀取不隨畫面消失而取消；再次出現時重讀幣別清單，沒有匯率時一併補讀
            send(SharedPresentation.quote.QuoteIntent.ScreenAppeared.shared)
        }
        .navigationTitle(Text("settings.more.label.quoteCalculator"))
        .toolbar {
            keyboardToolbar
        }
        .sheet(isPresented: isPresented(.currency)) {
            currencyPickerSheet
        }
        .sheet(isPresented: isPresented(.orderSource)) {
            orderSourcePickerSheet
        }
        .sheet(isPresented: isPresented(.paymentMethod)) {
            paymentMethodPickerSheet
        }
        .sheet(isPresented: isPresented(.feeItem)) {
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
                hasAvailableShare: viewState.hasAvailableShare,
                isLoading: viewState.isLoadingRates,
                onRetry: {
                    send(SharedPresentation.quote.QuoteIntent.RetryRequested.shared)
                },
                rateUnavailableReason: viewState.rateUnavailableReason,
                targetMarginLimitMessage: viewState.targetMarginLimitMessage(locale: locale)
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Quote.statusBanner)

            QuoteInputsCard(
                currencyCode: viewState.fromCurrencyCode,
                focus: $focusedField,
                value: {
                    valueBinding(for: $0)
                },
                onCurrencyPickerTapped: {
                    send(SharedPresentation.quote.QuoteIntent.CurrencyPickerTapped.shared)
                }
            )

            feesCard

            suggestedHero

            QuoteBreakdownCard(
                estimate: viewState.estimate,
                shareUnavailableMessage: viewState.targetMarginLimitMessage(locale: locale)
            )
        }
    }

    /// 訂單來源與付款方式選擇列，以及由它們帶入的費用清單
    var feesCard: some View {
        QuoteFeesCard(
            fees: viewState.fees,
            value: {
                valueBinding(for: $0)
            },
            focus: $focusedField,
            isPaymentMethodSelectable: viewState.isPaymentMethodSelectable,
            onFeeAddTapped: {
                send(SharedPresentation.quote.QuoteIntent.FeeItemPickerTapped.shared)
            },
            onFeeDeleted: {
                send(SharedPresentation.quote.QuoteIntent.FeeDeleted(name: $0))
            },
            onOrderSourceTapped: {
                send(SharedPresentation.quote.QuoteIntent.OrderSourcePickerTapped.shared)
            },
            onPaymentMethodTapped: {
                send(SharedPresentation.quote.QuoteIntent.PaymentMethodPickerTapped.shared)
            },
            orderSource: viewState.orderSource,
            paymentMethod: viewState.paymentMethod
        )
    }

    /// 建議售價 hero 卡
    @ViewBuilder
    var suggestedHero: some View {
        VStack(alignment: .leading, spacing: BLSpacing.extraSmall) {
            Text("quote.calculator.label.suggestedPrice")
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .textCase(.uppercase)

            Text(viewState.suggestedTWD, format: .optionalPlaceholder(.twd(locale: locale)))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
                .font(.system(size: heroPriceSize, weight: .bold))
                .monospacedDigit()

            heroMessage
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BLSpacing.large)
        .foregroundStyle(.white)
        .blHeroCardBackground()
        .blCardShadow()
        .accessibilityElement(children: .combine)
        .accessibilityValue(
            OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(viewState.suggestedTWD)
        )
        .accessibilityIdentifier(BLAccessibilityID.Quote.suggestedPriceValue)
    }

    /// 建議售價下方的一句話：預估獲利，或沒有建議售價的原因
    @ViewBuilder
    var heroMessage: some View {
        switch viewState.estimate {
        case .rateUnavailable:
            Text("quote.calculator.message.exchangeRateAvailable")
                .blTextStyle(.footnote)

        case .shareUnavailable:
            Text(viewState.targetMarginLimitMessage(locale: locale))
                .blTextStyle(.footnote)

        case .outOfRange:
            Text("quote.calculator.message.amountOutOfRange")
                .blTextStyle(.footnote)

        case .available(let result):
            if let profit = result.profit {
                Text(viewState.estimatedProfitMessage(profit: profit, locale: locale))
                    .blTextStyle(.footnote)
            }
        }
    }

    /// 數字鍵盤的完成按鈕
    var keyboardToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()

            Button {
                host.focusedField = nil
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
            options: viewState.availableCurrencyCodes,
            selection: .single(
                selected: viewState.fromCurrencyCode,
                onSelect: {
                    send(SharedPresentation.quote.QuoteIntent.CurrencySelected(code: $0))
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
            options: viewState.orderSourceOptions,
            selection: .single(
                selected: viewState.orderSource,
                onSelect: {
                    send(SharedPresentation.quote.QuoteIntent.OrderSourceSelected(name: $0))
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
            options: viewState.paymentMethodOptions,
            selection: .single(
                selected: viewState.paymentMethod,
                onSelect: {
                    send(SharedPresentation.quote.QuoteIntent.PaymentMethodSelected(name: $0))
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
            options: viewState.feeItemOptions,
            selection: .single(
                selected: "",
                onSelect: {
                    send(SharedPresentation.quote.QuoteIntent.FeeItemSelected(name: $0))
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

    /// 畫面目前顯示的值
    var viewState: QuoteViewState {
        host.viewState
    }

    /// 建立一個數值欄的綁定，寫入時送出正規化十進位字串
    ///
    /// - Parameter field: 數值欄
    /// - Returns: 讀宿主目前值的綁定；數值讀不懂時為 `nil`，不提供編輯
    func valueBinding(for field: QuoteViewState.FocusedField) -> Binding<Decimal>? {
        guard let value = viewState.value(of: field) else {
            return nil
        }
        // 輸入欄移除之前數值才消失時，維持最後讀得懂的數值，不當成 0
        return host.binding(
            { $0.value(of: field) ?? value },
            send: { field.changeIntent(value: $0) }
        )
    }

    /// 選擇器 sheet 的呈現綁定
    ///
    /// - Parameter picker: 要呈現的選擇器
    /// - Returns: 這個選擇器是否開啟的綁定
    func isPresented(_ picker: QuoteViewState.Picker) -> Binding<Bool> {
        Binding {
            viewState.presentedPicker == picker
        } set: { isPresented in
            // 選定時 Store 已經關閉選擇器，只在使用者自己關閉時通知
            guard !isPresented, viewState.presentedPicker == picker else {
                return
            }
            send(SharedPresentation.quote.QuoteIntent.PickerDismissed.shared)
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的報價試算畫面容器
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 包在導覽堆疊內的報價試算畫面
@MainActor private func quotePreview(viewState: QuoteViewState) -> some View {
    NavigationStack {
        QuoteView(host: QuoteStoreFactory.Handle(fixed: viewState).host, send: { _ in })
    }
}

#Preview("報價試算含訂單來源與費用") {
    quotePreview(viewState: .sample)
}

#Preview("報價試算匯率不可用") {
    quotePreview(
        viewState: .makeSample(
            rateStatus: .unavailable(reason: "quote.calculator.message.exchangeRateAvailable")
        )
    )
}

#Preview("報價試算毛利 100%") {
    quotePreview(
        viewState: .makeSample(
            itemPrice: 1_000,
            targetMarginPercent: 100,
            estimate: .shareUnavailable
        )
    )
}

#Preview("報價試算金額超出範圍") {
    quotePreview(viewState: .makeSample(itemPrice: 1_000, estimate: .outOfRange))
}

#endif
