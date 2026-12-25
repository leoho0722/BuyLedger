//
//  CampaignDetailViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團詳情顯示的值，由共用模組的開團詳情狀態對映
struct CampaignDetailViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 詳情顯示的開團識別值，建立 Store 時決定
    let campaignID: Campaign.ID

    /// 讀取開團的結果與內容
    let content: Content

    /// 是否只顯示尚未全部收款的客戶
    let isShowingUnpaidOnly: Bool

    /// 等待使用者確認的操作；沒有時為 `nil`
    let confirmation: CampaignConfirmation?

    /// 是否正在寫入，期間不能變更狀態、結團或刪除
    let isWriting: Bool

    /// 要告知使用者的事；沒有時為 `nil`
    let notice: CampaignNotice?
}

// MARK: - Init

extension CampaignDetailViewState {

    /// 由共用模組的開團詳情狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的開團詳情狀態
    ///   - campaignID: 詳情顯示的開團識別值
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ state: SharedPresentation.campaigns.CampaignDetailState,
        campaignID: Campaign.ID,
        reader: SharedFieldReader
    ) {
        self.init(
            campaignID: campaignID,
            content: Content(state.content, reader: reader),
            isShowingUnpaidOnly: state.isShowingUnpaidOnly,
            confirmation: state.confirmation.map { CampaignConfirmation($0) },
            isWriting: state.isWriting,
            notice: state.notice.map { CampaignNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension CampaignDetailViewState {

    /// 讀取開團的結果
    enum Content: Equatable, Sendable {

        /// 第一次讀取或重試中，還沒有內容
        case loading

        /// 還沒有任何內容可以顯示就失敗了
        case failed

        /// 已讀到開團
        ///
        /// - Parameter content: 開團資訊、結算與分貨
        case loaded(CampaignDetailContent)
    }
}

extension CampaignDetailViewState.Content {

    /// 由共用模組的詳情內容建立
    ///
    /// - Parameters:
    ///   - content: 共用模組的詳情內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ content: any SharedPresentation.campaigns.CampaignDetailContent,
        reader: SharedFieldReader
    ) {
        switch content.sealedType() {
        case .loading:
            self = .loading

        case .failed:
            self = .failed

        case .loaded(let loaded):
            self = .loaded(CampaignDetailContent(loaded.value, reader: reader))
        }
    }
}

// MARK: - Computed Properties

extension CampaignDetailViewState {

    /// 分貨區沒有可見客戶時的空狀態文案；只看未收款時表示客戶都已收款
    var distributionEmptyMessage: LocalizedStringResource {
        isShowingUnpaidOnly
            ? "campaigns.detail.message.allOrdersPaid"
            : "campaigns.detail.message.ordersAssignedCampaign"
    }

    /// 確認框或通知其中一個正在呈現，或等表單關閉後呈現
    var isPresentingModal: Bool {
        confirmation != nil || notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定詳情
    static var sample: CampaignDetailViewState {
        makeSample(content: .loaded(.sample))
    }

    #endif
}

// MARK: - Internal Method

#if DEBUG

extension CampaignDetailViewState {

    /// 建立 Preview、畫面快照與測試使用的固定內容
    ///
    /// - Parameters:
    ///   - campaignID: 詳情顯示的開團識別值
    ///   - content: 讀取開團的結果與內容
    ///   - isShowingUnpaidOnly: 是否只顯示尚未全部收款的客戶
    ///   - confirmation: 等待使用者確認的操作
    ///   - isWriting: 是否正在寫入
    ///   - notice: 要告知使用者的事
    /// - Returns: 固定內容
    static func makeSample(
        campaignID: Campaign.ID = "CMP-SAMPLE-KR-APR",
        content: Content = .loading,
        isShowingUnpaidOnly: Bool = false,
        confirmation: CampaignConfirmation? = nil,
        isWriting: Bool = false,
        notice: CampaignNotice? = nil
    ) -> CampaignDetailViewState {
        CampaignDetailViewState(
            campaignID: campaignID,
            content: content,
            isShowingUnpaidOnly: isShowingUnpaidOnly,
            confirmation: confirmation,
            isWriting: isWriting,
            notice: notice
        )
    }
}

#endif
