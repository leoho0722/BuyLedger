//
//  CampaignPresentationFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/20.
//

import ComposableArchitecture
import SwiftUI

@testable import BuyLedger

/// 提供開團呈現測試共用的確認框與提示 alert
enum CampaignPresentationFeatureTestSupport {}

// MARK: - Internal Method

extension CampaignPresentationFeatureTestSupport {

    /// 建立使用者拒絕行事曆權限時可前往系統設定的提示
    ///
    /// - Returns: 提供前往設定與取消兩個按鈕的提示 alert
    static func accessDeniedAlert() -> AlertState<CampaignPresentationFeature.Destination.Alert> {
        AlertState {
            TextState("campaigns.general.label.calendarAccessRequired")
        } actions: {
            ButtonState(action: .openSettings) {
                TextState("orders.general.label.openSettings")
            }
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            TextState("campaigns.general.message.allowCalendarAccess")
        }
    }

    /// 建立結團確認對話框
    ///
    /// - Parameters:
    ///   - id: 要結團的開團識別碼
    ///   - name: 要結團的開團名稱
    /// - Returns: 結團提示狀態
    static func settleAlert(
        id: Campaign.ID,
        name: String
    ) -> CampaignPresentationFeature.Destination.State {
        .alert(
            AlertState<CampaignPresentationFeature.Destination.Alert> {
                TextState("campaigns.detail.label.campaignSettlement")
            } actions: {
                ButtonState(action: .confirmSettle(id)) {
                    TextState("campaigns.list.label.settle")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(
                    LocalizedStringResource(
                        "campaigns.detail.message.settleUndoneNotice",
                        defaultValue: "\(name)"
                    )
                )
            }
        )
    }

    /// 建立刪除確認對話框
    ///
    /// - Parameters:
    ///   - id: 要刪除的開團識別碼
    ///   - name: 要刪除的開團名稱
    /// - Returns: 刪除提示狀態
    static func deletionAlert(
        id: Campaign.ID,
        name: String
    ) -> CampaignPresentationFeature.Destination.State {
        .alert(
            AlertState<CampaignPresentationFeature.Destination.Alert> {
                TextState("orders.general.label.deleteCampaign")
            } actions: {
                ButtonState(role: .destructive, action: .confirmDelete(id)) {
                    TextState("common.action.button.delete")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(
                    LocalizedStringResource(
                        "campaigns.detail.message.deleteUndoneNotice",
                        defaultValue: "\(name)"
                    )
                )
            }
        )
    }

    /// 建立標題為「操作失敗」的寫入失敗通知
    ///
    /// - Parameter message: 要顯示的錯誤訊息
    /// - Returns: 錯誤提示 alert
    static func failureAlert(
        _ message: LocalizedStringKey
    ) -> AlertState<CampaignPresentationFeature.Destination.Alert> {
        titledAlert("orders.list.label.operationFailed", message: message)
    }

    /// 建立只有「知道了」按鈕、標題自訂的提示 alert
    ///
    /// - Parameters:
    ///   - title: 提示標題
    ///   - message: 提示訊息
    /// - Returns: 提示 alert 狀態
    static func titledAlert(
        _ title: LocalizedStringKey,
        message: LocalizedStringKey
    ) -> AlertState<CampaignPresentationFeature.Destination.Alert> {
        AlertState {
            TextState(title)
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            TextState(message)
        }
    }
}
