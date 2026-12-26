//
//  BLFormProblemFeedbackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `blFormProblemFeedback(_:)` 的單元測試，在真實視窗裡確認表單捲到說明原因的列
@MainActor
struct BLFormProblemFeedbackTests {

    /// 驗證原因出現時長表單捲到最下面的說明，表單先整個換成讀取中再出現時也一樣，再次失敗時再捲動一次
    ///
    /// - Parameter isReplacingForm: 說明出現之前表單是否先整個換成讀取中
    /// - Throws: 沒有可以顯示的視窗，或等待期間被取消時丟出錯誤
    @Test("原因出現時捲到說明，表單和說明同時出現時也一樣", arguments: [false, true])
    func blFormProblemFeedback_原因在畫面外_捲到說明(isReplacingForm: Bool) async throws {
        // Given
        let model = FormModel()
        let window = try await ViewLayoutMeasurementSupport.show(LongForm(model: model))
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        try #require(await waitUntil { formOffset(in: window) != nil })
        let offsetBeforeProblem = try #require(formOffset(in: window))

        for _ in 0..<2 {
            // When
            model.notice = nil
            model.isLoading = isReplacingForm
            // 等畫面套用沒有原因的狀態；同一輪更新內清除再出現，畫面看到的是沒有改變
            try #require(
                await waitUntil { rowCount(in: window) == (isReplacingForm ? nil : 60) }
            )
            formView(in: window)?.setContentOffset(.zero, animated: false)
            model.notice = BLFormProblemNotice(reason: .reloadFailed, message: "failed")
            model.isLoading = false

            // Then
            let isScrolled = try await waitUntil {
                (formOffset(in: window) ?? 0) > offsetBeforeProblem + 1_000
            }
            #expect(isScrolled, "表單沒有捲到說明：\(String(describing: formOffset(in: window)))")
        }
    }

    /// 驗證開團表單由讀取中換回表單而且同時有原因時，放大字級下捲到最下面的說明
    ///
    /// - Parameter problem: 開團沒有存成功的原因
    /// - Throws: 沒有可以顯示的視窗，或等待期間被取消時丟出錯誤
    @Test(
        "開團表單讀取結束同時出現原因時捲到說明",
        arguments: [CampaignFormProblem.reloadFailed, .removedElsewhere]
    )
    func campaignEditView_讀取結束同時出現原因_捲到說明(
        problem: CampaignFormProblem
    ) async throws {
        // Given
        let store = CampaignFormStore(viewState: .makeSample(name: "四月韓國團"))
        let host = store.handle.host
        let view = CampaignEditView(host: host, send: { host.send($0) })
            .environment(\.dynamicTypeSize, .accessibility3)
        let window = try await ViewLayoutMeasurementSupport.show(view)
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        try #require(await waitUntil { formOffset(in: window) != nil })
        let offsetBeforeProblem = try #require(formOffset(in: window))
        store.viewStateOnIntent = .makeSample(phase: .loading, name: "四月韓國團")
        host.send(CampaignEditFormIntent.LatestContentRequested.shared)
        try #require(await waitUntil { formOffset(in: window) == nil })

        // When
        store.viewStateOnIntent = .makeSample(name: "四月韓國團", problem: problem)
        host.send(CampaignEditFormIntent.LatestContentRequested.shared)

        // Then
        let isScrolled = try await waitUntil {
            (formOffset(in: window) ?? 0) > offsetBeforeProblem + 100
        }
        #expect(isScrolled, "表單沒有捲到說明：\(String(describing: formOffset(in: window)))")
    }
}

// MARK: - Nested Types

private extension BLFormProblemFeedbackTests {

    /// 開團表單的 Store 替身
    typealias CampaignFormStore = MockScreenStore<
        CampaignEditFormViewState,
        any SharedPresentation.campaigns.CampaignEditFormIntent,
        CampaignEditFormViewOutput
    >

    /// 送給開團表單共用 Store 的意圖
    typealias CampaignEditFormIntent = SharedPresentation.campaigns.CampaignEditFormIntent

    /// 表單的狀態
    @MainActor
    @Observable
    final class FormModel {

        /// 是否換成讀取中的畫面
        var isLoading = false

        /// 正在說明的原因
        var notice: BLFormProblemNotice?
    }

    /// 說明在畫面外的長表單
    struct LongForm: View {

        /// 表單的狀態
        let model: FormModel

        /// 讀取中的畫面，或 60 列與最下面的說明
        var body: some View {
            NavigationStack {
                content
                    .blFormProblemFeedback(model.isLoading ? nil : model.notice)
            }
        }

        /// 依狀態顯示讀取中或表單
        @ViewBuilder
        private var content: some View {
            if model.isLoading {
                ProgressView()
            } else {
                Form {
                    ForEach(0..<60, id: \.self) {
                        Text(verbatim: "Row \($0)")
                    }

                    if let notice = model.notice {
                        Text(verbatim: notice.message)
                            .id(notice.row)
                    }
                }
            }
        }
    }
}

// MARK: - Private Method

private extension BLFormProblemFeedbackTests {

    /// 視窗裡表單使用的捲動視圖
    ///
    /// - Parameter window: 顯示表單的視窗
    /// - Returns: 捲動視圖；沒有顯示表單時為 `nil`
    func formView(in window: UIWindow) -> UICollectionView? {
        var pending: [UIView] = [window]
        while let view = pending.popLast() {
            if let formView = view as? UICollectionView {
                return formView
            }
            pending += view.subviews
        }
        return nil
    }

    /// 表單目前的列數
    ///
    /// - Parameter window: 顯示表單的視窗
    /// - Returns: 第一個區段的列數；沒有顯示表單時為 `nil`
    func rowCount(in window: UIWindow) -> Int? {
        formView(in: window)?.numberOfItems(inSection: 0)
    }

    /// 表單目前捲動的位置
    ///
    /// - Parameter window: 顯示表單的視窗
    /// - Returns: 垂直方向的位置；沒有顯示表單時為 `nil`
    func formOffset(in window: UIWindow) -> CGFloat? {
        formView(in: window)?.contentOffset.y
    }

    /// 等待條件成立，最多五秒
    ///
    /// - Parameter condition: 要等的條件
    /// - Returns: 結束時條件是否成立
    /// - Throws: 等待期間被取消時丟出錯誤
    func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(5))
        while !condition(), clock.now < deadline {
            try await clock.sleep(for: .milliseconds(10))
        }
        return condition()
    }
}
