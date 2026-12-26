//
//  CampaignPresentationFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `CampaignPresentationFeature` 的單元測試，涵蓋表單輸出的轉送、關閉，以及 sheet 關閉期間仍佔用畫面
@MainActor
struct CampaignPresentationFeatureTests {

    // MARK: - Properties

    /// 建立表單固定替身的工廠
    private let forms = MockCampaignEditFormStoreFactory()

    /// 驗證表單儲存後的改名與提醒要求各自委派一次，存好後移除表單，sheet 關閉動畫結束前仍佔用畫面
    @Test("儲存後委派改名與提醒並移除表單")
    func form_儲存後_委派改名與提醒並移除表單() async {
        // Given
        let request = CampaignReminderRequest.removalFailed(campaignID: "C1")
        let store = makeStore()

        // When
        await store.send(
            .form(.delegate(.campaignRenamed(previousName: "三月日本團", name: "四月韓國團")))
        )
        await store.receive(\.delegate.campaignRenamed)
        await store.send(.form(.delegate(.reminderRequested(request))))
        await store.receive(\.delegate.reminderRequested, request)
        await store.send(.form(.delegate(.saved)))

        // Then
        await store.receive(\.formCloseRequested) {
            $0.form = nil
            $0.isFormClosing = true
        }
        await store.finish()
        #expect(store.state.isOccupiedByForm)
    }

    /// 驗證表單要求關閉後移除表單，再呈現另一個表單時不留著前一個的關閉進度
    @Test("要求關閉後移除表單，之後可以再開啟")
    func form_要求關閉_移除表單後可以再開啟() async {
        // Given
        let store = makeStore()

        // When
        await store.send(.form(.delegate(.closeRequested)))

        // Then
        await store.receive(\.formCloseRequested) {
            $0.form = nil
            $0.isFormClosing = true
        }
        await store.finish()
        var reopened = store.state
        reopened.presentForm(forms.makeHandle())
        #expect(reopened.form?.handle === forms.handles.last)
        #expect(!reopened.isFormClosing)
        #expect(reopened.isOccupiedByForm)
    }

    /// 驗證補送的關閉要求帶著前一個表單的識別值時，不會關掉目前的表單
    ///
    /// - Throws: 替身沒有建立表單時丟出錯誤
    @Test("前一個表單補送的關閉要求不影響目前的表單")
    func formCloseRequested_前一個表單的識別值_目前的表單留著() async throws {
        // Given
        let store = makeStore()
        let previous = forms.makeHandle()

        // When
        await store.send(.formCloseRequested(ObjectIdentifier(previous)))

        // Then
        await store.finish()
        let current = try #require(forms.handles.first)
        #expect(store.state.form?.handle === current)
        #expect(!store.state.isFormClosing)
    }

    /// 驗證關閉動畫結束後不再佔用畫面，等待中的確認框與通知可以呈現
    @Test("關閉動畫結束後不再佔用畫面")
    func finishFormClosing_關閉動畫結束_不再佔用畫面() {
        // Given
        let handle = forms.makeHandle()
        var state = CampaignPresentationFeature.State()
        state.presentForm(handle)
        state.closeForm(id: ObjectIdentifier(handle))
        let isOccupiedWhileClosing = state.isOccupiedByForm

        // When
        state.finishFormClosing()

        // Then
        #expect(isOccupiedWhileClosing)
        #expect(!state.isOccupiedByForm)
    }
}

// MARK: - Private Method

private extension CampaignPresentationFeatureTests {

    /// 建立正在呈現表單的測試 `store`
    ///
    /// - Returns: 已放入一個表單元素的測試 `store`
    func makeStore() -> TestStoreOf<CampaignPresentationFeature> {
        var initial = CampaignPresentationFeature.State()
        initial.presentForm(forms.makeHandle())
        return TestStore(initialState: initial) {
            CampaignPresentationFeature()
        }
    }
}
