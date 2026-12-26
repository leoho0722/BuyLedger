//
//  CampaignEditFormViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團表單顯示的值，由共用模組的開團表單狀態對映
struct CampaignEditFormViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 是新增開團還是編輯既有開團
    let isNewCampaign: Bool

    /// 表單內容是否讀好
    let phase: Phase

    /// 正在輸入的內容
    let draft: CampaignDraft

    /// 是否有還沒儲存的修改
    let isDirty: Bool

    /// 儲存時發現名稱和其他開團重複；修改名稱後清除
    let isNameTaken: Bool

    /// 沒有存成功，或最新內容沒有載入的原因；沒有時為 `nil`
    let problem: CampaignFormProblem?

    /// 正在儲存或已經儲存，期間不能修改、儲存或關閉
    let isSaving: Bool

    /// 是否正在詢問要不要捨棄修改
    let isDiscardConfirmationPresented: Bool

    /// 是否可以儲存
    let canSave: Bool

    /// 是否可以放棄目前的輸入，改載入最新內容
    let canLoadLatest: Bool
}

// MARK: - Init

extension CampaignEditFormViewState {

    /// 由共用模組的開團表單狀態建立
    ///
    /// - Parameter state: 共用模組的開團表單狀態
    init(_ state: SharedPresentation.campaigns.CampaignEditFormState) {
        self.init(
            isNewCampaign: state.isNewCampaign,
            phase: Phase(state.phase),
            draft: CampaignDraft(state.draft),
            isDirty: state.isDirty,
            isNameTaken: state.isNameTaken,
            problem: state.problem.map { CampaignFormProblem($0) },
            isSaving: state.isSaving,
            isDiscardConfirmationPresented: state.isDiscardConfirmationPresented,
            canSave: state.canSave,
            canLoadLatest: state.canLoadLatest
        )
    }
}

// MARK: - Nested Types

extension CampaignEditFormViewState {

    /// 表單內容的讀取進度
    enum Phase: Equatable, Sendable {

        /// 讀取要編輯的開團中
        case loading

        /// 可以輸入
        case ready

        /// 讀取失敗，可以重試
        case loadFailed
    }

    /// 表單可取得焦點的欄位，依畫面的視覺順序宣告
    enum FocusedField: Hashable {

        /// 開團名稱
        case name

        /// 備註
        case notes
    }
}

extension CampaignEditFormViewState.Phase {

    /// 由共用模組的讀取進度建立
    ///
    /// 列出每個進度、沒有 `default`，共用模組新增進度時編譯失敗
    ///
    /// - Parameter phase: 共用模組的讀取進度
    init(_ phase: SharedPresentation.campaigns.CampaignFormPhase) {
        switch phase {
        case .LOADING:
            self = .loading

        case .READY:
            self = .ready

        case .LOAD_FAILED:
            self = .loadFailed
        }
    }
}

// MARK: - Computed Properties

extension CampaignEditFormViewState {

    /// 導覽標題
    var title: LocalizedStringResource {
        isNewCampaign ? "campaigns.list.label.addCampaign" : "campaigns.list.label.editCampaign"
    }

    /// 捨棄確認是否呈現中；表單本身的 sheet 由父層的狀態表示
    var isPresentingModal: Bool {
        isDiscardConfirmationPresented
    }

    /// 是否阻擋下滑關閉：儲存中，或有還沒儲存的修改；取消鍵改以彈窗確認
    var isDismissDisabled: Bool {
        isSaving || (phase == .ready && isDirty)
    }

    #if DEBUG

    /// Preview 使用的固定表單，新增開團
    static var sample: CampaignEditFormViewState {
        makeSample()
    }

    #endif
}

// MARK: - Internal Method

extension CampaignEditFormViewState {

    /// 狀態改變之後應該聚焦的輸入欄；讀取中與儲存中沒有可以輸入的欄位，收起鍵盤
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        phase == .ready && !isSaving ? current : nil
    }

    /// 表單捲動與朗讀用的說明；讀取中表單不在畫面上，沒有說明
    ///
    /// - Parameter locale: App 語言的 `locale`
    /// - Returns: 正在說明的原因；沒有時為 `nil`
    func problemNotice(locale: Locale) -> BLFormProblemNotice? {
        guard phase == .ready else {
            return nil
        }
        if let problem {
            return problem.notice(locale: locale)
        }
        guard isNameTaken else {
            return nil
        }
        return BLFormProblemNotice(
            reason: .inputRejected,
            message: AppLanguage.resolve(
                "campaigns.edit.message.anotherCampaignAlready",
                locale: locale
            )
        )
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和剛開啟的新增表單相同
    ///
    /// - Parameters:
    ///   - isNewCampaign: 是新增開團還是編輯既有開團
    ///   - phase: 表單內容是否讀好
    ///   - name: 開團名稱
    ///   - wantsReminder: 是否要有訂購提醒
    ///   - isDirty: 是否有還沒儲存的修改
    ///   - isNameTaken: 名稱是否和其他開團重複
    ///   - problem: 沒有存成功的原因
    ///   - isSaving: 是否正在儲存
    ///   - isDiscardConfirmationPresented: 是否正在詢問要不要捨棄修改
    /// - Returns: 固定內容
    static func makeSample(
        isNewCampaign: Bool = true,
        phase: Phase = .ready,
        name: String = "",
        wantsReminder: Bool = false,
        isDirty: Bool = false,
        isNameTaken: Bool = false,
        problem: CampaignFormProblem? = nil,
        isSaving: Bool = false,
        isDiscardConfirmationPresented: Bool = false
    ) -> CampaignEditFormViewState {
        let isEditable = phase == .ready && !isSaving
        return CampaignEditFormViewState(
            isNewCampaign: isNewCampaign,
            phase: phase,
            draft: CampaignDraft(
                name: name,
                openDate: Date(timeIntervalSince1970: 1_775_779_200),
                closeDate: Date(timeIntervalSince1970: 1_775_779_200),
                status: .ongoing,
                notes: "",
                wantsReminder: wantsReminder,
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_782_800)
            ),
            isDirty: isDirty,
            isNameTaken: isNameTaken,
            problem: problem,
            isSaving: isSaving,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            canSave: isEditable && !name.isEmpty && (problem == nil || problem == .saveFailed),
            canLoadLatest: isEditable
                && (problem == .changedElsewhere || problem == .reloadFailed)
        )
    }

    #endif
}
