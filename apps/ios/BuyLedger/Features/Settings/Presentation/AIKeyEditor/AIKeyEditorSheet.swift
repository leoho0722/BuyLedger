//
//  AIKeyEditorSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import LeoKit
import SwiftUI

/// 輸入、儲存與清除自填 AI 摘要金鑰的 sheet
///
/// 輸入中的金鑰只留在這裡，儲存時交出一次；App 鎖定或版面變化後重新呈現 sheet 時要重新輸入
struct AIKeyEditorSheet: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 輸入中的金鑰
    @State private var key = ""

    /// 清除前的確認是否呈現
    @Binding private var isClearConfirmationPresented: Bool

    /// sheet 顯示的值
    private let editor: SettingsViewState.AIKeyEditor

    /// 取消鍵的處理
    private let onCancel: () -> Void

    /// 儲存鍵的處理
    private let onSave: OnSave

    /// 確認清除後的處理
    private let onClear: () -> Void

    // MARK: - Init

    /// 建立自填金鑰的 sheet
    ///
    /// - Parameters:
    ///   - editor: sheet 顯示的值
    ///   - isClearConfirmationPresented: 清除前的確認是否呈現
    ///   - onCancel: 取消鍵的處理
    ///   - onSave: 儲存鍵的處理
    ///   - onClear: 確認清除後的處理
    init(
        editor: SettingsViewState.AIKeyEditor,
        isClearConfirmationPresented: Binding<Bool>,
        onCancel: @escaping () -> Void,
        onSave: @escaping OnSave,
        onClear: @escaping () -> Void
    ) {
        self.editor = editor
        self._isClearConfirmationPresented = isClearConfirmationPresented
        self.onCancel = onCancel
        self.onSave = onSave
        self.onClear = onClear
    }

    // MARK: - Body

    /// 只組合表單、工具列與清除前的確認
    var body: some View {
        NavigationStack {
            Form {
                keySection

                problemSection

                if editor.hasOwnKey {
                    clearSection
                }
            }
            .blReadableScrollContent(.form)
            .scrollDismissesKeyboard(.interactively)
            .blFormProblemFeedback(problemNotice)
            .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeyEditorRoot)
            .navigationTitle(Text("settings.preference.label.aiKey"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                toolbarContent
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // 有輸入時不能往下滑關閉，避免誤觸後要重新貼上
        .interactiveDismissDisabled(editor.isWriting || !key.isEmpty)
        .alert(
            "settings.preference.label.clearAiKeyConfirmation",
            isPresented: $isClearConfirmationPresented
        ) {
            Button("settings.preference.label.clearAiKey", role: .destructive, action: onClear)
                .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeyClearConfirmButton)

            Button("common.action.cancel", role: .cancel) {}
        } message: {
            Text("settings.preference.message.clearAiKey")
        }
    }
}

// MARK: - Private Views

private extension AIKeyEditorSheet {

    /// 輸入欄與金鑰存放位置的說明
    var keySection: some View {
        Section {
            SecureField("settings.preference.message.pasteAiKey", text: $key)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit(save)
                .disabled(editor.isWriting)
                .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeyField)
        } header: {
            Text(
                LocalizedStringResource(
                    "settings.preference.label.providerApiKey",
                    defaultValue: "\(editor.providerName)"
                )
            )
        } footer: {
            Text(
                LocalizedStringResource(
                    "settings.preference.message.aiKeyStorage",
                    defaultValue: "\(editor.providerName)"
                )
            )
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// 沒有存成功或沒有清除的說明
    @ViewBuilder
    var problemSection: some View {
        if let problem = editor.problem {
            Section {
                Text(problem.message)
                    .foregroundStyle(LKColor.dangerInk)
                    .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeyProblemMessage)
                    .id(BLFormProblemNotice.Row.problem)
            }
        }
    }

    /// 目前使用自己的金鑰，並提供清除
    var clearSection: some View {
        Section {
            Button("settings.preference.label.clearAiKey", role: .destructive) {
                isClearConfirmationPresented = true
            }
            .disabled(editor.isWriting)
            .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeyClearButton)
        } footer: {
            Text("settings.preference.message.ownAiKeyInUse")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// 取消與儲存鍵
    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("common.action.cancel", action: onCancel)
                .disabled(editor.isWriting)
                .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeyCancelButton)
        }

        ToolbarItem(placement: .confirmationAction) {
            Button(action: save) {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSave)
            .accessibilityLabel(Text("settings.preference.label.saveAiKey"))
            .accessibilityIdentifier(BLAccessibilityID.Settings.aiKeySaveButton)
        }
    }
}

// MARK: - Nested Types

extension AIKeyEditorSheet {

    /// 儲存鍵的處理
    ///
    /// - Parameter key: 輸入的金鑰
    typealias OnSave = (_ key: String) -> Void
}

// MARK: - Private Method

private extension AIKeyEditorSheet {

    /// 有內容而且沒有寫入進行中時才能儲存
    var canSave: Bool {
        !editor.isWriting && !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 剛出現的說明，讓表單捲到那一列並朗讀
    var problemNotice: BLFormProblemNotice? {
        editor.problem.map {
            BLFormProblemNotice(
                reason: .saveFailed,
                message: AppLanguage(locale: locale).resolve($0.message)
            )
        }
    }

    /// 交出輸入的金鑰
    func save() {
        guard canSave else {
            return
        }
        onSave(key)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("還沒有自己的金鑰") {
    AIKeyEditorSheet(
        editor: SettingsViewState.AIKeyEditor(
            providerName: "Anthropic",
            hasOwnKey: false,
            isConfirmingClear: false,
            isWriting: false,
            problem: nil
        ),
        isClearConfirmationPresented: .constant(false),
        onCancel: {},
        onSave: { _ in },
        onClear: {}
    )
}

#Preview("清除失敗") {
    AIKeyEditorSheet(
        editor: SettingsViewState.AIKeyEditor(
            providerName: "Anthropic",
            hasOwnKey: true,
            isConfirmingClear: false,
            isWriting: false,
            problem: SettingsViewState.AIKeyProblem(operation: .clear, reason: .failed)
        ),
        isClearConfirmationPresented: .constant(false),
        onCancel: {},
        onSave: { _ in },
        onClear: {}
    )
}

#endif
