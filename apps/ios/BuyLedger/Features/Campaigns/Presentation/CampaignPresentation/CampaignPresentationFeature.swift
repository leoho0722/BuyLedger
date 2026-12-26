//
//  CampaignPresentationFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 開團表單的呈現：持有表單的共用 Store 元素，記錄 sheet 是否還在關閉，並把表單的輸出交給容器
///
/// 確認框與通知由清單與詳情的共用 Store 持有，表單離開畫面之後才輪到它們呈現
@Reducer
struct CampaignPresentationFeature {

    // MARK: - State

    /// 表單元素與 sheet 的關閉進度
    @ObservableState
    struct State: Equatable {

        /// 呈現中的表單元素；沒有開啟表單時為 `nil`
        var form: FormElement.State?

        /// 表單的 sheet 是否正在關閉：從移除元素到關閉動畫結束為止
        var isFormClosing = false

        /// 畫面是否被表單佔用；佔用時呈現的 alert 會被系統略過，要等表單離開
        var isOccupiedByForm: Bool {
            form != nil || isFormClosing
        }

        /// 呈現表單
        ///
        /// - Parameter handle: 表單的共用 Store
        mutating func presentForm(_ handle: CampaignEditFormStoreFactory.Handle) {
            form = FormElement.State(handle: handle)
            isFormClosing = false
        }

        /// 移除指定的表單並開始等待關閉動畫；已經換成另一個表單時不動
        ///
        /// - Parameter id: 要移除的表單識別值
        mutating func closeForm(id: ObjectIdentifier) {
            guard form?.id == id else {
                return
            }
            form = nil
            isFormClosing = true
        }

        /// 表單的關閉動畫已結束
        mutating func finishFormClosing() {
            isFormClosing = false
        }
    }

    // MARK: - Action

    /// 表單的輸出、關閉與交給容器的委派
    enum Action {

        /// 交給容器處理的事
        ///
        /// - Parameter action: 改名或提醒要求
        case delegate(Delegate)

        /// 表單元素的事件
        ///
        /// - Parameter action: 元素送出的事件
        case form(FormElement.Action)

        /// 表單要求關閉；帶著識別值，移除元素之後補送的要求不會關掉另一個表單
        ///
        /// - Parameter id: 要關閉的表單識別值
        case formCloseRequested(ObjectIdentifier)

        /// 表單儲存後要由容器處理的事
        @CasePathable
        enum Delegate: Equatable {

            /// 開團改了名稱
            ///
            /// - Parameters:
            ///   - from: 改名前的名稱
            ///   - to: 改名後的名稱
            case campaignRenamed(from: String, to: String)

            /// 有提醒的事要交給開團清單
            ///
            /// - Parameter request: 提醒要求
            case reminderRequested(CampaignReminderRequest)
        }
    }

    // MARK: - Body

    /// 組合表單元素，元素本身沒有邏輯
    var body: some ReducerOf<Self> {
        Reduce(core)
            .ifLet(\.form, action: \.form) {
                FormElement()
            }
    }
}

// MARK: - Nested Types

extension CampaignPresentationFeature {

    /// 開團表單的元素
    typealias FormElement = SharedStoreElementFeature<
        CampaignEditFormViewState,
        any SharedPresentation.campaigns.CampaignEditFormIntent,
        CampaignEditFormViewOutput
    >
}

// MARK: - Internal Method

extension CampaignPresentationFeature {

    /// 把表單的輸出轉成呈現事件，收到 `.delegate`、sheet 下滑關閉與移除元素時補送都經過這裡
    ///
    /// - Parameters:
    ///   - output: 表單共用 Store 的輸出
    ///   - id: 送出輸出的表單識別值
    /// - Returns: 呈現事件
    static func action(
        forForm output: CampaignEditFormViewOutput,
        of id: ObjectIdentifier
    ) -> Action {
        switch output {
        case .campaignRenamed(let previousName, let name):
            .delegate(.campaignRenamed(from: previousName, to: name))

        case .reminderRequested(let request):
            .delegate(.reminderRequested(request))

        case .closeRequested, .saved:
            .formCloseRequested(id)
        }
    }
}

extension CampaignPresentationFeature.State {

    /// 表單持有的共用 Store，沒有開啟表單時是 `nil`
    ///
    /// - Parameter embed: 把呈現事件包成父層事件
    /// - Returns: 表單持有的共用 Store
    func sharedStore<ParentAction: SendableMetatype>(
        embed: @escaping @MainActor (_ action: CampaignPresentationFeature.Action) -> ParentAction
    ) -> SharedStoreEntry<ParentAction>? {
        guard let form else {
            return nil
        }
        let id = form.id
        return SharedStoreEntry(form.handle) { output in
            embed(CampaignPresentationFeature.action(forForm: output, of: id))
        }
    }
}

// MARK: - Private Method

private extension CampaignPresentationFeature {

    /// 把表單的輸出轉成後續事件，並移除要求關閉的表單
    ///
    /// - Parameters:
    ///   - state: 呈現狀態，直接就地修改
    ///   - action: 表單的輸出、關閉或委派事件
    /// - Returns: 後續的事件，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .delegate:
            return .none

        case .form(.delegate(let output)):
            guard let id = state.form?.id else {
                return .none
            }
            return .send(Self.action(forForm: output, of: id))

        case .formCloseRequested(let id):
            state.closeForm(id: id)
            return .none
        }
    }
}
