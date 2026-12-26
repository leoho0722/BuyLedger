//
//  CampaignEditFormViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignEditFormViewState` 的單元測試，涵蓋表單欄位的對映、標題與焦點
@MainActor
struct CampaignEditFormViewStateTests {

    /// 驗證讀取進度的三種值各對映成一種
    @Test("讀取進度逐一對映")
    func init_讀取進度_逐一對映() {
        // Given
        let phases: [SharedPresentation.campaigns.CampaignFormPhase] = [
            .LOADING,
            .READY,
            .LOAD_FAILED,
        ]

        // When
        let mapped = phases.map { CampaignEditFormViewState(makeState(phase: $0)).phase }

        // Then
        #expect(mapped == [.loading, .ready, .loadFailed])
    }

    /// 驗證輸入內容、名稱重複、問題與確認都對映，能否儲存與載入最新內容採用共用模組的判斷
    @Test("輸入內容、問題與能否儲存都對映")
    func init_編輯中的表單_每個欄位逐一對映() {
        // Given
        let state = makeState(
            phase: .READY,
            problem: .CHANGED_ELSEWHERE,
            isDiscardConfirmationPresented: true
        )

        // When
        let viewState = CampaignEditFormViewState(state)

        // Then
        #expect(
            viewState == CampaignEditFormViewState(
                isNewCampaign: false,
                phase: .ready,
                draft: CampaignDraft(
                    name: "四月韓國團",
                    openDate: Date(timeIntervalSince1970: 1_775_779_200),
                    closeDate: Date(timeIntervalSince1970: 1_777_507_200),
                    status: .closed,
                    notes: "集運倉收滿即出。",
                    wantsReminder: true,
                    reminderTimestamp: Date(timeIntervalSince1970: 1_777_420_800)
                ),
                isDirty: false,
                isNameTaken: true,
                problem: .changedElsewhere,
                isSaving: false,
                isDiscardConfirmationPresented: true,
                canSave: false,
                canLoadLatest: true
            )
        )
        #expect(viewState.isPresentingModal)
    }

    // spectra-scenario: sheet-dismissal-safeguard / Dirty edit sheet resists swipe-to-dismiss
    // spectra-scenario: sheet-dismissal-safeguard / Clean edit sheet dismisses freely
    /// 驗證可以輸入且有還沒儲存的修改，或儲存中時阻擋下滑關閉，其他時候不阻擋
    @Test("有還沒儲存的修改或儲存中時阻擋下滑關閉")
    func isDismissDisabled_各種表單狀態_只在修改過或儲存中阻擋() {
        // Given
        let viewStates: [CampaignEditFormViewState] = [
            .makeSample(),
            .makeSample(isDirty: true),
            .makeSample(isSaving: true),
            .makeSample(phase: .loadFailed, isDirty: true),
        ]

        // When
        let isDisabled = viewStates.map(\.isDismissDisabled)

        // Then
        #expect(isDisabled == [false, true, true, false])
    }

    /// 驗證導覽標題分辨新增與編輯
    ///
    /// - Parameters:
    ///   - isNewCampaign: 是否為新增
    ///   - expected: 預期標題
    @Test("標題分辨新增與編輯", arguments: zip([true, false], ["新增開團", "編輯開團"]))
    func title_新增與編輯_顯示各自的標題(isNewCampaign: Bool, expected: String) {
        // Given
        let viewState = CampaignEditFormViewState.makeSample(isNewCampaign: isNewCampaign)

        // When
        let title = AppLanguage.traditionalChinese.resolve(viewState.title)

        // Then
        #expect(title == expected)
    }

    /// 驗證可以輸入時焦點不動，讀取中、讀取失敗與儲存中收起鍵盤
    @Test("可以輸入時焦點不動，儲存中收起鍵盤")
    func resolvedFocus_不能輸入_收起鍵盤() {
        // Given
        let ready = CampaignEditFormViewState.makeSample(name: "四月韓國團")
        let blocked: [CampaignEditFormViewState] = [
            .makeSample(phase: .loading),
            .makeSample(phase: .loadFailed),
            .makeSample(name: "四月韓國團", isSaving: true),
        ]

        // When
        let kept = ready.resolvedFocus(from: .makeSample(), current: .notes)
        let cleared = blocked.map { $0.resolvedFocus(from: ready, current: .notes) }

        // Then
        #expect(kept == .notes)
        #expect(cleared == [nil, nil, nil])
    }

    /// 驗證表單在畫面上時才有說明，沒有存成功的原因優先於重複的名稱
    @Test("讀取中沒有說明，再次失敗時說明會重新出現")
    func problemNotice_各種狀態_表單在畫面上才有說明() {
        // Given
        let states: [CampaignEditFormViewState] = [
            .makeSample(phase: .loading, problem: .reloadFailed),
            .makeSample(problem: .reloadFailed),
            .makeSample(isNameTaken: true, problem: .saveFailed),
            .makeSample(isNameTaken: true),
            .makeSample(),
        ]

        // When
        let notices = states.map {
            $0.problemNotice(locale: AppLanguage.traditionalChinese.locale)
        }

        // Then
        #expect(
            notices == [
                nil,
                BLFormProblemNotice(
                    reason: .reloadFailed,
                    message: "無法載入最新內容，請再試一次。"
                ),
                BLFormProblemNotice(reason: .saveFailed, message: "開團儲存失敗，請稍後再試。"),
                BLFormProblemNotice(
                    reason: .inputRejected,
                    message: "已有其他開團使用這個名稱，請改用不同名稱。"
                ),
                nil,
            ]
        )
    }
}

// MARK: - Private Method

private extension CampaignEditFormViewStateTests {

    /// 建立編輯既有開團的表單狀態，名稱和其他開團重複
    ///
    /// - Parameters:
    ///   - phase: 讀取進度
    ///   - problem: 沒有存成功的原因
    ///   - isDiscardConfirmationPresented: 是否正在詢問要不要捨棄修改
    /// - Returns: 共用模組的表單狀態
    func makeState(
        phase: SharedPresentation.campaigns.CampaignFormPhase,
        problem: SharedPresentation.campaigns.CampaignFormProblem? = nil,
        isDiscardConfirmationPresented: Bool = false
    ) -> SharedPresentation.campaigns.CampaignEditFormState {
        SharedPresentation.campaigns.CampaignEditFormState(
            isNewCampaign: false,
            phase: phase,
            draft: SharedPresentation.campaigns.CampaignDraft(
                name: "四月韓國團",
                openDateEpochMillis: 1_775_779_200_000,
                closeDateEpochMillis: 1_777_507_200_000,
                status: .CLOSED,
                notes: "集運倉收滿即出。",
                wantsReminder: true,
                reminderEpochMillis: 1_777_420_800_000
            ),
            isNameTaken: true,
            problem: problem,
            isSaving: false,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented
        )
    }
}
