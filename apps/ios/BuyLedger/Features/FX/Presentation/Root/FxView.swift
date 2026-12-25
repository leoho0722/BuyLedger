//
//  FxView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 匯率工具畫面
struct FxView: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時解除幣別名稱的單行限制
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 金額輸入欄與換算結果的字級，隨 Dynamic Type 縮放 (以 `.title` 為基準)
    @ScaledMetric(relativeTo: .title) private var heroAmountSize: CGFloat = 32

    /// 數值欄位的鍵盤焦點鏡像
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: FxViewState.FocusedField?

    /// 匯率頁共用 Store 的宿主，提供畫面的值、焦點與輸入欄的綁定
    let host: FxStoreFactory.Host

    /// 把使用者的操作交給匯率頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.fx.FxIntent) -> Void

    // MARK: - Body

    /// FX 畫面內容
    var body: some View {
        ScrollView {
            content
                .padding(BLSpacing.large)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .blReadableScrollContent(.form)
        .background(.blBackground)
        .accessibilityIdentifier(BLAccessibilityID.Fx.root)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: host)
        .task {
            // Store 隨更多堆疊保留，讀取不隨畫面消失而取消；再次出現時重新讀取
            send(SharedPresentation.fx.FxIntent.ScreenAppeared.shared)
        }
        .navigationTitle(Text("settings.more.label.exchangeRates"))
        .toolbar {
            keyboardToolbar
        }
        .sheet(isPresented: isCurrencyPickerPresented) {
            currencyPickerSheet
        }
    }
}

// MARK: - Private Views

private extension FxView {

    /// FX 畫面主要內容
    @ViewBuilder
    var content: some View {
        VStack(alignment: .leading, spacing: BLSpacing.large) {
            FxStatusBanner(
                errorMessage: viewState.loadFailureMessage,
                isLoading: viewState.isLoading,
                onRetry: {
                    send(SharedPresentation.fx.FxIntent.RetryRequested.shared)
                },
                snapshotDate: viewState.rateDate
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Fx.statusBanner)

            converterCard

            quickAmountRow

            FxRatesList(
                rates: viewState.listedRates,
                rateSourceSubtitle: viewState.rateSourceSubtitle(locale: locale)
            )
        }
    }

    /// 換算卡片：幣別選擇、金額輸入與 TWD 結果
    @ViewBuilder
    var converterCard: some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                Text("orders.list.label.from")
                    .font(BLTypographyStyle.caption.font.weight(.semibold))
                    .foregroundStyle(.blSecondaryLabel)
                    .textCase(.uppercase)

                currencyPicker

                Text("orders.detail.label.amount")
                    .padding(.top, BLSpacing.small)
                    .font(BLTypographyStyle.caption.font.weight(.semibold))
                    .foregroundStyle(.blSecondaryLabel)
                    .textCase(.uppercase)

                amountField

                Divider()
                    .padding(.vertical, BLSpacing.small)

                conversionResult
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 來源幣別選擇按鈕
    @ViewBuilder
    var currencyPicker: some View {
        Button {
            send(SharedPresentation.fx.FxIntent.CurrencyPickerTapped.shared)
        } label: {
            HStack(spacing: BLSpacing.small) {
                Text("fx.rates.label.sourceCurrency")
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .foregroundStyle(.blSecondaryLabel)

                Spacer()

                Text(viewState.fromCurrencyCode.formatted(.currencyName(locale: locale)))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .foregroundStyle(.blLabel)

                Image(systemName: "chevron.right")
                    .font(BLTypographyStyle.caption.font.weight(.semibold))
                    .foregroundStyle(.blTertiaryLabel)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, BLSpacing.small)
            .padding(.horizontal, BLSpacing.medium)
            .background(.blFillTertiary)
            .clipShape(RoundedRectangle(cornerRadius: BLRadius.medium, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: BLRadius.medium, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(BLAccessibilityID.Fx.currencyPickerButton)
    }

    /// 金額輸入欄的外框，內容讀不懂時仍保留位置與識別碼
    var amountField: some View {
        amountInput
            .padding(.vertical, BLSpacing.medium)
            .padding(.horizontal, BLSpacing.medium)
            .font(.system(size: heroAmountSize, weight: .bold))
            .monospacedDigit()
            .background(.blFillQuaternary)
            .clipShape(RoundedRectangle(cornerRadius: BLRadius.medium, style: .continuous))
            .keyboardType(.decimalPad)
            .accessibilityIdentifier(BLAccessibilityID.Fx.amountField)
    }

    /// 金額輸入欄；金額讀不懂時顯示「—」，不提供編輯
    @ViewBuilder
    var amountInput: some View {
        if let amountBinding {
            BLNumberField(
                "fx.rates.action.enterAmount",
                value: amountBinding,
                format: .number.precision(.fractionLength(0...2)).grouping(.never),
                focus: $focusedField,
                equals: .amount
            )
        } else {
            let placeholder = OptionalPlaceholderFormatStyle(Decimal.FormatStyle.number).format(nil)
            Text(verbatim: placeholder)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text("fx.rates.action.enterAmount"))
                .accessibilityValue(Text(verbatim: placeholder))
        }
    }

    /// 換算結果區塊，算不出來時說明金額超出範圍
    @ViewBuilder
    var conversionResult: some View {
        let twdFormat: Decimal.FormatStyle.Currency = .twd(locale: locale)
        let optionalTwdFormat = OptionalPlaceholderFormatStyle(twdFormat)

        VStack(alignment: .leading, spacing: BLSpacing.extraSmall) {
            Text("fx.rates.label.twd")
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .foregroundStyle(.blAccent)

            Text(viewState.convertedTWD, format: optionalTwdFormat)
                .font(.system(size: heroAmountSize, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.blAccent)

            if viewState.isConversionOutOfRange {
                Text("quote.calculator.message.amountOutOfRange")
                    .blTextStyle(.caption)
                    .foregroundStyle(.blSecondaryLabel)
            }

            Text(viewState.conversionLabel(locale: locale))
                .blTextStyle(.caption)
                .foregroundStyle(.blSecondaryLabel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BLSpacing.medium)
        .background(.blAccent.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: BLRadius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(optionalTwdFormat.format(viewState.convertedTWD))
        .accessibilityIdentifier(BLAccessibilityID.Fx.convertedValue)
    }

    /// 快速金額按鈕列
    @ViewBuilder
    var quickAmountRow: some View {
        HStack(spacing: BLSpacing.small) {
            ForEach(presetAmounts, id: \.self) { value in
                Button {
                    send(
                        SharedPresentation.fx.FxIntent.AmountChanged(
                            amount: CanonicalDecimal(value).text
                        )
                    )
                } label: {
                    Text(value.formatted(.number.precision(.fractionLength(0)).locale(locale)))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, BLSpacing.small)
                        .font(BLTypographyStyle.footnote.font.weight(.semibold))
                        .background(
                            viewState.amount == value
                                ? .blAccent.opacity(0.18)
                                : .blFillTertiary
                        )
                        .foregroundStyle(viewState.amount == value ? .blAccent : .blLabel)
                        .clipShape(
                            RoundedRectangle(cornerRadius: BLRadius.small, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(
                    BLAccessibilityID.Fx.presetAmountButton(amount: "\(value)")
                )
            }
        }
    }

    /// 數字鍵盤的完成按鈕
    @ToolbarContentBuilder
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
                    send(SharedPresentation.fx.FxIntent.CurrencySelected(code: $0))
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
}

// MARK: - Private Method

private extension FxView {

    /// 畫面目前顯示的值
    var viewState: FxViewState {
        host.viewState
    }

    /// 金額欄的綁定，寫入時送出正規化十進位字串；金額讀不懂時為 `nil`
    var amountBinding: Binding<Decimal>? {
        guard let amount = viewState.amount else {
            return nil
        }
        // 輸入欄移除之前金額才變成讀不懂時，維持最後讀得懂的金額，不當成 0
        return host.binding(
            { $0.amount ?? amount },
            send: {
                SharedPresentation.fx.FxIntent.AmountChanged(amount: CanonicalDecimal($0).text)
            }
        )
    }

    /// 幣別選擇 sheet 的呈現綁定
    var isCurrencyPickerPresented: Binding<Bool> {
        Binding {
            viewState.isCurrencyPickerPresented
        } set: { isPresented in
            // 選定幣別時 Store 已經關閉選擇器，只在使用者自己關閉時通知
            guard !isPresented, viewState.isCurrencyPickerPresented else {
                return
            }
            send(SharedPresentation.fx.FxIntent.PickerDismissed.shared)
        }
    }

    /// 預設金額按鈕使用的金額
    var presetAmounts: [Decimal] {
        [10_000, 50_000, 100_000, 500_000]
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的匯率工具畫面容器
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 包在導覽堆疊內的匯率工具畫面
@MainActor private func fxPreview(viewState: FxViewState) -> some View {
    NavigationStack {
        FxView(host: FxStoreFactory.Handle(fixed: viewState).host, send: { _ in })
    }
}

#Preview("匯率工具初始") {
    fxPreview(viewState: .sampleWithoutRates())
}

#Preview("匯率工具載入中") {
    fxPreview(viewState: .sampleWithoutRates(isLoading: true))
}

#Preview("匯率工具錯誤") {
    fxPreview(
        viewState: .sampleWithoutRates(loadFailureMessage: "fx.rates.message.networkErrorOccurred")
    )
}

#Preview("匯率工具已連線") {
    fxPreview(viewState: .sample)
}

#endif
