//
//  FxView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 匯率工具畫面
struct FxView: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時並排內容改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 判定匯率時間所屬月日與時分的時區
    @Environment(\.timeZone) private var timeZone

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
                .padding(LKSpacing.spacing16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .blReadableScrollContent(.form)
        .background(LKColor.bgCanvas)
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
        VStack(alignment: .leading, spacing: LKSpacing.spacing16) {
            FxStatusBanner(
                errorMessage: viewState.loadFailureMessage,
                isLoading: viewState.isLoading,
                onRetry: {
                    send(SharedPresentation.fx.FxIntent.RetryRequested.shared)
                },
                rateMessage: viewState.rateStatusMessage(timeZone: timeZone, locale: locale)
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Fx.statusBanner)

            converterCard

            quickAmountRow

            FxRatesList(
                rates: viewState.listedRates,
                rateSourceSubtitle: viewState.rateSourceSubtitle(
                    timeZone: timeZone,
                    locale: locale
                )
            )
        }
    }

    /// 換算卡片：幣別選擇、金額輸入與 TWD 結果
    @ViewBuilder
    var converterCard: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                Text("orders.list.label.from")
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textSecondary)
                    .textCase(.uppercase)

                currencyPicker

                Text("orders.detail.label.amount")
                    .padding(.top, LKSpacing.spacing8)
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textSecondary)
                    .textCase(.uppercase)

                amountField

                Divider()
                    .padding(.vertical, LKSpacing.spacing8)

                conversionResult
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 來源幣別選擇按鈕，輔助字級時標題與幣別改為上下排列
    @ViewBuilder
    var currencyPicker: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))

        Button {
            send(SharedPresentation.fx.FxIntent.CurrencyPickerTapped.shared)
        } label: {
            layout {
                Text("fx.rates.label.sourceCurrency")
                    .font(LKFont.label)
                    .foregroundStyle(LKColor.textSecondary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                HStack(spacing: LKSpacing.spacing8) {
                    Text(viewState.fromCurrencyCode.formatted(.currencyName(locale: locale)))
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .font(LKFont.label)
                        .foregroundStyle(LKColor.textPrimary)

                    Image(systemName: "chevron.right")
                        .font(LKFont.labelSm)
                        .foregroundStyle(LKColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, LKSpacing.spacing8)
            .padding(.horizontal, LKSpacing.spacing12)
            .frame(maxWidth: .infinity, minHeight: LKSize.tapMinIos, alignment: .leading)
            .background(LKColor.bgSubtle)
            .clipShape(LKShape.md)
            .contentShape(LKShape.md)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(BLAccessibilityID.Fx.currencyPickerButton)
    }

    /// 金額輸入欄的外框，內容讀不懂時仍保留位置與識別碼
    var amountField: some View {
        amountInput
            .padding(.vertical, LKSpacing.spacing12)
            .padding(.horizontal, LKSpacing.spacing12)
            .font(LKFont.display.weight(.bold))
            .monospacedDigit()
            .background(LKColor.bgSubtle)
            .clipShape(LKShape.md)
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

        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text("fx.rates.label.twd")
                .font(LKFont.labelSm)
                .foregroundStyle(LKColor.brandInk)

            Text(viewState.convertedTWD, format: optionalTwdFormat)
                .blSingleLineAmount()
                .font(LKFont.display.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(LKColor.brandInk)

            if viewState.isConversionOutOfRange {
                Text("quote.calculator.message.amountOutOfRange")
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.brandInk)
            }

            Text(viewState.conversionLabel(locale: locale))
                .font(LKFont.caption)
                .foregroundStyle(LKColor.brandInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(LKSpacing.spacing12)
        .background(LKColor.brandSubtle)
        .clipShape(LKShape.md)
        .accessibilityElement(children: .combine)
        .accessibilityValue(optionalTwdFormat.format(viewState.convertedTWD))
        .accessibilityIdentifier(BLAccessibilityID.Fx.convertedValue)
    }

    /// 快速金額按鈕列，輔助字級時改為上下排列以免金額從中間折行
    @ViewBuilder
    var quickAmountRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))

        layout {
            ForEach(presetAmounts, id: \.self) { value in
                let isSelected = viewState.amount == value

                Button {
                    send(
                        SharedPresentation.fx.FxIntent.AmountChanged(
                            amount: CanonicalDecimal(value).text
                        )
                    )
                } label: {
                    Text(value.formatted(.number.precision(.fractionLength(0)).locale(locale)))
                        .font(LKFont.footnote.weight(.semibold))
                        .foregroundStyle(isSelected ? LKColor.brandInk : LKColor.textPrimary)
                        .padding(.vertical, LKSpacing.spacing8)
                        .frame(maxWidth: .infinity, minHeight: LKSize.tapMinIos)
                        .background(
                            isSelected ? LKColor.brandSubtle : LKColor.bgSurface,
                            in: LKShape.md
                        )
                        .overlay {
                            LKShape.md.stroke(
                                isSelected ? LKColor.brand : LKColor.borderControl,
                                lineWidth: LKSize.hairline
                            )
                        }
                        .contentShape(LKShape.md)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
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

#Preview("匯率工具已讀到匯率") {
    fxPreview(viewState: .sample)
}

#endif
