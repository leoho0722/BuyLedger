//
//  CampaignEditFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/30.
//

import ComposableArchitecture
import Foundation

/// 新增或編輯開團 (Campaign) 的表單功能
@Reducer
struct CampaignEditFeature {

    // MARK: - State

    /// 編輯與新增開團表單的狀態
    @ObservableState
    struct State: Equatable, Identifiable, Sendable {

        /// 原始開團；`nil` 代表新增流程
        let original: Campaign?

        /// 目前取得鍵盤焦點的欄位；`nil` 代表無焦點
        var focusedField: Field?

        /// 納入未儲存變更判斷的七個草稿欄位
        var draft: CampaignDraft

        /// 父層拒絕儲存的原因；`nil` 表示沒有錯誤
        var nameConflictMessage: LocalizedStringResource?

        /// 捨棄未儲存變更的確認彈窗
        @Presents var destination: Destination.State?

        /// 表單的穩定識別值，供 `SwiftUI` sheet item 使用
        let id: UUID

        /// 開啟表單時的初始草稿，用於判斷是否變更
        let initialDraft: CampaignDraft

        /// 名稱欄位綁定的草稿名稱；畫面綁這個屬性，改名時才能清除過期的重名訊息
        var draftName: String {
            get {
                draft.name
            }
            set {
                draft.name = newValue
            }
        }

        /// 草稿是否有未儲存變更
        var isDirty: Bool {
            draft != initialDraft
        }

        /// 名稱去掉頭尾空白後是否可送出，重名由父層驗證
        var canSave: Bool {
            !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        /// 導覽標題的本地化 key；沒有原開團時為新增，否則為編輯
        var navigationTitleKey: LocalizedStringResource {
            original == nil
                ? "campaigns.list.label.addCampaign"
                : "campaigns.list.label.editCampaign"
        }

        /// 依原始開團建立草稿狀態
        ///
        /// - Parameters:
        ///   - original: 要編輯的開團；`nil` 表示新增
        ///   - id: 表單識別值
        ///   - currentDate: 新開團日期與表單預設值使用的時間
        ///   - isReminderWanted: 是否建立訂購提醒
        ///   - reminderTimestamp: 訂購提醒時間
        init(
            original: Campaign? = nil,
            id: UUID,
            currentDate: Date,
            isReminderWanted: Bool = false,
            reminderTimestamp: Date
        ) {
            self.original = original
            let draft = CampaignDraft(
                original: original,
                currentDate: currentDate,
                wantsReminder: isReminderWanted,
                reminderTimestamp: reminderTimestamp
            )
            self.draft = draft
            self.initialDraft = draft
            self.id = id
        }

        /// 依原始開團與提醒連結建立草稿狀態，並決定提醒開關與提醒時間
        ///
        /// - Parameters:
        ///   - original: 要編輯的開團；`nil` 表示新增
        ///   - link: 原始開團目前的提醒連結；`nil` 表示沒有提醒
        ///   - id: 表單識別值
        ///   - now: 新開團日期、表單預設值與預設提醒時間使用的現在時間
        ///   - calendar: 換算預設提醒時間的曆法與時區
        /// - Note: 有連結時開啟提醒並沿用連結的時間，否則取結單日 (新開團取今天) 的上午九點
        init(
            original: Campaign? = nil,
            link: CampaignReminderLink? = nil,
            id: UUID,
            now: Date,
            calendar: Calendar
        ) {
            self.init(
                original: original,
                id: id,
                currentDate: now,
                isReminderWanted: link != nil,
                reminderTimestamp: link?.reminderTimestamp
                    ?? CampaignReminderRequest.defaultTimestamp(
                        closeDate: original?.closeDate,
                        now: now,
                        calendar: calendar
                    )
            )
        }

        /// 表單可取得焦點的欄位，依畫面的視覺順序宣告
        enum Field: Hashable {

            /// 開團名稱
            case name

            /// 備註
            case notes
        }
    }

    // MARK: - Action

    /// 表單可處理的事件
    enum Action: BindableAction, Equatable {

        /// `SwiftUI` 雙向繫結事件
        ///
        /// - Parameter action: 要更新的欄位與值
        case binding(BindingAction<State>)

        /// 使用者在表單上的操作
        ///
        /// - Parameter action: 儲存或取消的操作
        case view(View)

        /// 交給父層驗證與處理的儲存意圖
        ///
        /// - Parameter action: 要交給父層的請求
        case delegate(Delegate)

        /// 捨棄確認的呈現與按鈕事件
        ///
        /// - Parameter action: Destination 的呈現或操作事件
        case destination(PresentationAction<Destination.Action>)

        /// 使用者在表單上的操作
        @CasePathable
        enum View: Equatable {

            /// 使用者按下儲存
            case saveButtonTapped

            /// 使用者按下取消
            case cancelButtonTapped
        }

        /// 要交給父層處理的請求
        @CasePathable
        enum Delegate: Equatable {

            /// 名稱有效，請父層驗證重名後儲存
            ///
            /// - Parameter request: 原開團、去空白名稱與完整草稿
            case saveRequested(SaveRequest)
        }
    }

    // MARK: - Dependencies

    /// 由父層注入的關閉效果
    @Dependency(\.dismiss) private var dismiss

    // MARK: - Body

    /// 組合繫結、表單邏輯與捨棄確認
    var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
    }
}

// MARK: - Nested Types

extension CampaignEditFeature {

    /// 開團編輯表單可呈現的確認或提示
    @Reducer
    enum Destination {

        /// 顯示確認或提示的 alert
        ///
        /// - Parameter alert: 要呈現的標題、訊息與按鈕
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// Destination 可接收的 alert 事件
        @CasePathable
        enum Action {

            /// alert 的按鈕事件
            ///
            /// - Parameter action: 使用者選取的選項
            case alert(Alert)
        }

        /// 捨棄確認彈窗的選項
        @CasePathable
        enum Alert: Equatable {

            /// 確認捨棄未儲存變更並關閉表單
            case discard
        }
    }

    /// 子層名稱驗證通過後交給父層的完整儲存意圖
    struct SaveRequest: Equatable, Sendable {

        /// 原開團；`nil` 表示新增
        let original: Campaign?

        /// 已去掉頭尾空白的開團名稱
        let name: String

        /// 完整草稿，保留表單輸入與提醒意圖
        let draft: CampaignDraft
    }
}

// MARK: - Internal Method

extension CampaignEditFeature.Destination.State {

    /// 建立開團編輯表單的捨棄確認
    ///
    /// - Returns: 包含確認內容的 Destination state
    static func discardConfirmation() -> Self {
        .alert(
            AlertState {
                TextState("orders.list.label.discardChanges")
            } actions: {
                ButtonState(role: .destructive, action: .discard) {
                    TextState("orders.list.label.discardChanges")
                }
                ButtonState(role: .cancel) {
                    TextState("orders.list.label.keepEditing")
                }
            } message: {
                TextState("campaigns.edit.message.campaignHasUnsaved")
            }
        )
    }
}

// MARK: - Equatable

extension CampaignEditFeature.Destination.State: Equatable {}

extension CampaignEditFeature.Destination.Action: Equatable {}

// MARK: - Private Method

private extension CampaignEditFeature {

    /// 處理表單驗證、送出與取消，重名判定留給父層
    ///
    /// - Parameters:
    ///   - state: 要更新的表單狀態
    ///   - action: 要處理的表單事件
    /// - Returns: 儲存請求或關閉表單的效果
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding(\.draftName):
            state.nameConflictMessage = nil
            return .none

        case .binding:
            return .none

        case .view(.saveButtonTapped):
            let name = state.draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                return .none
            }
            let request = SaveRequest(original: state.original, name: name, draft: state.draft)
            return .send(.delegate(.saveRequested(request)))

        case .view(.cancelButtonTapped):
            guard state.isDirty else {
                return .run { _ in
                    await dismiss()
                }
            }
            state.destination = .discardConfirmation()
            return .none

        case .delegate:
            return .none

        case .destination(.presented(.alert(.discard))):
            return .run { _ in
                await dismiss()
            }

        case .destination:
            return .none
        }
    }
}
