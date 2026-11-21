//
//  CampaignEditFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/19.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 提供開團編輯測試共用的原開團、狀態建立操作與捨棄確認
enum CampaignEditFeatureTestSupport {}

// MARK: - Internal Method

extension CampaignEditFeatureTestSupport {

    /// 建立固定內容的原開團，供編輯與請求內容斷言使用
    ///
    /// - Returns: 識別值為 C1 的進行中開團
    static func original() -> Campaign {
        Campaign.fixture(
            id: "C1",
            name: "三月團",
            openDate: Date(timeIntervalSince1970: 0),
            status: .ongoing,
            notes: ""
        )
    }

    /// 建立固定識別值與時間的表單狀態
    ///
    /// - Parameter original: 原開團；沒有時建立新增表單
    /// - Returns: 尚未修改的表單狀態
    static func makeState(original: Campaign? = nil) -> CampaignEditFeature.State {
        CampaignEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: Date(timeIntervalSince1970: 0),
            reminderTimestamp: Date(timeIntervalSince1970: 0)
        )
    }

    /// 建立表單有未儲存變更時，按下取消會呈現的捨棄確認
    ///
    /// - Returns: 捨棄或繼續編輯的確認框
    static func discardAlert() -> AlertState<CampaignEditFeature.Destination.Alert> {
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
    }
}
