//
//  SettingsView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 設定頁畫面
struct SettingsView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 輸入欄的鍵盤焦點
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: SettingsViewState.FocusedField?

    /// 設定頁共用 Store 的宿主，提供畫面的值、焦點與輸入元件的綁定
    let host: SettingsStoreFactory.Host

    /// 把使用者的操作交給設定頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.settings.SettingsIntent) -> Void

    // MARK: - Body

    /// 只組合設定頁的七個區段與整頁修飾器
    var body: some View {
        Form {
            languageSection

            aiSummarySection

            defaultCurrencySection

            monthlyGoalSection

            appLockSection

            aboutSection

            if viewState.showsMigrationStatusEntry {
                dataMigrationSection
            }
        }
        .blReadableScrollContent(.form)
        .accessibilityIdentifier(BLAccessibilityID.Settings.root)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: host)
        .task {
            // Store 隨更多堆疊保留；啟動後才下載完成的幣別清單，再次出現時才會列出來
            send(SettingsIntent.ScreenAppeared.shared)
        }
        .rootNavigationTitle("orders.edit.title.settings", language: viewState.language)
        .toolbar {
            keyboardToolbar
        }
        .alert(
            Text("settings.preference.label.unableEnableApp"),
            isPresented: isAlertPresented,
            presenting: viewState.alert
        ) { _ in
            Button("common.action.label.close", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
    }
}

// MARK: - Private Views

private extension SettingsView {

    /// App 語言選擇區段
    var languageSection: some View {
        Section("orders.list.label.language") {
            Picker("orders.detail.label.appLanguage", selection: language) {
                ForEach(AppLanguage.allCases) {
                    // menu 會重建選項，identifier 可能無法傳到 item
                    Text(verbatim: $0.title)
                        .accessibilityIdentifier(
                            BLAccessibilityID.Settings.languageOption($0.rawValue)
                        )
                        .tag($0)
                }
            }
            .accessibilityIdentifier(BLAccessibilityID.Settings.languagePicker)
        }
    }

    /// AI 商品明細總結設定區段
    var aiSummarySection: some View {
        Section {
            Toggle("settings.preference.label.enableAiSummary", isOn: isAISummaryEnabled)
                .accessibilityIdentifier(BLAccessibilityID.Settings.aiSummaryToggle)

            modelRow

            if viewState.aiModelOptions == .unavailable {
                modelsUnavailableRows
            }
        } header: {
            Text("orders.general.label.aiItemSummary")
        } footer: {
            Text("settings.preference.message.tapAiSummary")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// AI 摘要目前使用的模型；可以選擇或自行輸入時，點選後推入選擇畫面
    @ViewBuilder
    var modelRow: some View {
        if viewState.canChooseAIModel {
            NavigationLink {
                SettingsAIModelPicker(viewState: viewState) {
                    send(SettingsIntent.AiSummaryModelSelected(model: $0))
                }
            } label: {
                modelLabel
            }
            .accessibilityIdentifier(BLAccessibilityID.Settings.aiSummaryModelRow)
        } else {
            modelLabel
                .accessibilityIdentifier(BLAccessibilityID.Settings.aiSummaryModelRow)
        }
    }

    /// 目前模型的名稱，還沒收到選單時加上載入中的指示
    var modelLabel: some View {
        LabeledContent("orders.general.label.model") {
            HStack(spacing: LKSpacing.spacing8) {
                Text(verbatim: viewState.aiModel.name)

                if viewState.aiModelOptions == .loading {
                    ProgressView()
                        .controlSize(.small)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("orders.general.label.model"))
        .accessibilityValue(modelAccessibilityValue)
    }

    /// 沒有選單可以使用時的說明與重試
    @ViewBuilder
    var modelsUnavailableRows: some View {
        Text("settings.preference.message.aiModelsUnavailable")
            .foregroundStyle(LKColor.textSecondary)
            .accessibilityIdentifier(BLAccessibilityID.Settings.aiSummaryModelsUnavailable)

        Button("common.action.button.retry") {
            send(SettingsIntent.AiModelMenuRetryTapped.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.Settings.aiSummaryModelsRetryButton)
    }

    /// 預設幣別設定區段
    var defaultCurrencySection: some View {
        Section("orders.edit.label.defaultCurrency") {
            NavigationLink {
                currencyPicker
            } label: {
                LabeledContent("orders.general.label.newOrderDefault") {
                    Text(viewState.defaultCurrency.rawValue, format: .currencyName(locale: locale))
                }
            }
            .accessibilityIdentifier(BLAccessibilityID.Settings.defaultCurrencyRow)
        }
    }

    /// 預設幣別選擇器
    @ViewBuilder
    var currencyPicker: some View {
        OptionPickerSheet(
            title: "settings.preference.label.selectDefaultCurrency",
            options: viewState.availableCurrencies.map(\.rawValue),
            selection: .single(
                selected: viewState.defaultCurrency.rawValue,
                onSelect: {
                    send(SettingsIntent.DefaultCurrencySelected(code: $0))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.currenciesAvailable",
                description: "orders.edit.message.internetConnectionRequired"
            ),
            labeling: CurrencyDisplayName.optionLabeling(locale: locale),
            isSearchEnabled: true,
            isEmbedded: true
        )
    }

    /// 月度淨獲利目標設定區段
    var monthlyGoalSection: some View {
        Section {
            monthlyGoalRow
        } header: {
            Text("settings.preference.label.monthlyNetProfit")
        } footer: {
            Text("settings.preference.message.dashboardHeroProgress")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// 每月目標金額欄；金額讀不懂時顯示空值，不提供編輯
    @ViewBuilder
    var monthlyGoalRow: some View {
        if let monthlyProfitGoalTWD {
            BLNumberField(
                "dashboard.overview.label.goalAmount",
                value: monthlyProfitGoalTWD,
                format: .number.precision(.fractionLength(0)).grouping(.never),
                focus: $focusedField,
                equals: .monthlyGoal
            )
            .accessibilityIdentifier(BLAccessibilityID.Settings.monthlyGoalField)
            .keyboardType(.numberPad)
        } else {
            Text(verbatim: "—")
                .accessibilityIdentifier(BLAccessibilityID.Settings.monthlyGoalField)
                .accessibilityLabel(Text("dashboard.overview.label.goalAmount"))
                .accessibilityValue(Text(verbatim: "—"))
        }
    }

    /// App 鎖定設定區段
    var appLockSection: some View {
        Section {
            Toggle(viewState.biometryType.unlockTitle, isOn: isBiometricUnlockEnabled)
                .accessibilityIdentifier(BLAccessibilityID.Settings.appLockToggle)
        } header: {
            Text("settings.preference.label.appLock")
        } footer: {
            Text(viewState.protectionDescription)
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// App 版本與作者資訊區段
    var aboutSection: some View {
        Section("settings.preference.label.about") {
            LabeledContent("settings.preference.label.version", value: viewState.appVersion)
                .accessibilityIdentifier(BLAccessibilityID.Settings.versionRow)

            LabeledContent("settings.preference.label.author", value: "Leo Ho")
        }
    }

    /// 資料遷移狀態頁的入口區段，狀態頁由父層的導覽堆疊推入
    var dataMigrationSection: some View {
        Section {
            NavigationLink(
                "settings.migration.label.dataMigration",
                value: Route.migrationStatus
            )
            .accessibilityIdentifier(BLAccessibilityID.Settings.dataMigrationRow)
        }
    }

    /// 數字鍵盤的完成按鈕
    @ToolbarContentBuilder
    var keyboardToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()

            Button {
                focusedField = nil
            } label: {
                Image(systemName: "checkmark")
            }
            .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
            .accessibilityLabel(Text("common.action.button.done"))
        }
    }
}

// MARK: - Nested Types

extension SettingsView {

    /// 設定頁要求父層推入的子頁
    enum Route: Hashable {

        /// 資料遷移狀態頁
        case migrationStatus
    }
}

private extension SettingsView {

    /// 設定頁送給共用 Store 的意圖
    typealias SettingsIntent = SharedPresentation.settings.SettingsIntent
}

// MARK: - Private Method

private extension SettingsView {

    /// 畫面目前顯示的值
    var viewState: SettingsViewState {
        host.viewState
    }

    /// App 語言選擇器的綁定
    var language: Binding<AppLanguage> {
        host.binding(
            { $0.language },
            send: { SettingsIntent.LanguageSelected(language: $0.sharedLanguage) }
        )
    }

    /// AI 商品明細總結開關的綁定
    var isAISummaryEnabled: Binding<Bool> {
        host.binding(
            { $0.isAISummaryEnabled },
            send: { SettingsIntent.AiSummaryToggled(isEnabled: $0) }
        )
    }

    /// 「模型」列朗讀的值
    var modelAccessibilityValue: Text {
        guard let loadingDescription = viewState.aiModelLoadingDescription else {
            return Text(verbatim: viewState.aiModel.name)
        }
        return Text(loadingDescription)
    }

    /// 每月目標金額欄的綁定，金額讀不懂時為 `nil`
    var monthlyProfitGoalTWD: Binding<Decimal>? {
        guard let goal = viewState.monthlyProfitGoalTWD else {
            return nil
        }
        // 輸入欄移除之前金額才變成讀不懂時，維持最後讀得懂的金額，不當成 0
        return host.binding(
            { $0.monthlyProfitGoalTWD ?? goal },
            send: { SettingsIntent.MonthlyGoalChanged(amountTwd: CanonicalDecimal($0).text) }
        )
    }

    /// App 鎖定開關的綁定
    ///
    /// 啟用時先驗證，驗證成功之前讀回的仍是關閉；失敗或取消時開關因此回到關閉
    var isBiometricUnlockEnabled: Binding<Bool> {
        host.binding(
            { $0.isBiometricUnlockEnabled },
            send: { SettingsIntent.AppLockToggled(isEnabled: $0) }
        )
    }

    /// 無法啟用 App 鎖定的說明是否呈現
    var isAlertPresented: Binding<Bool> {
        host.binding(
            { $0.alert != nil },
            send: { _ in SettingsIntent.AlertDismissed.shared }
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.edit.title.settings") {
    NavigationStack {
        SettingsView(host: SettingsStoreFactory.Handle(fixed: .sample).host, send: { _ in })
            .navigationDestination(for: SettingsView.Route.self) { _ in
                EmptyView()
            }
    }
}

#endif
