//
//  CampaignLoadFeatureAutoCloseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignLoadFeature` 的單元測試，以 TestStore 逐步驗證載入流程中逾期開團的自動結單判定與寫回
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct CampaignLoadFeatureAutoCloseTests {

    /// 驗證載入時已過結單日的開團自動改為已結束並寫回，未到期的開團維持進行中
    @Test
    func loadRequested_目前日期晚於結束日期_自動轉為已結束() async {
        // Given
        let pastDue = Campaign.fixture(
            id: "past",
            name: "過期團",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .ongoing
        )
        let future = Campaign(
            id: "future",
            name: "未到團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: Date(timeIntervalSince1970: 1_778_371_200),
            status: .ongoing,
            settledDate: nil,
            notes: ""
        )

        let savedCampaigns = LockIsolated<[Campaign]>([])
        let stored = LockIsolated([pastDue, future])
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                stored.value
            }
            $0.campaignService.saveCampaign = { campaign in
                savedCampaigns.withValue {
                    $0.append(campaign)
                }
                stored.setValue([campaign, future])
            }
        }

        let transitioned = Campaign(
            id: "past",
            name: "過期團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .closed,
            settledDate: nil,
            notes: ""
        )

        // When
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // Then
        await store.receive(\.campaignsResponse) {
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$campaigns.withLock {
                $0 = [transitioned, future]
            }
            $0.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.delegate.contentApplied)
        await store.receive(\.autoCloseResponse) {
            $0.refreshGate.isHoldingRefreshes = false
        }
        await store.receive(\.campaignsResponse)
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(savedCampaigns.value == [transitioned])
    }

    /// 驗證隔日收到載入結果時，已過結束日期的開團改為已結束，寫回儲存並更新共用開團
    @Test
    func campaignsResponse_隔日已超過結束日期_自動轉為已結束() async {
        // Given
        let closeDate = Date(timeIntervalSince1970: 1_777_539_600)
        let campaign = Campaign(
            id: "next-day",
            name: "隔日團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: closeDate,
            status: .ongoing,
            settledDate: nil,
            notes: ""
        )
        let closedCampaign = Campaign(
            id: "next-day",
            name: "隔日團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: closeDate,
            status: .closed,
            settledDate: nil,
            notes: ""
        )
        let savedCampaigns = LockIsolated<[Campaign]>([])
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.date = .constant(Date(timeIntervalSince1970: 1_777_597_200))
            $0.campaignService.fetchCampaigns = {
                savedCampaigns.value
            }
            $0.campaignService.saveCampaign = { savedCampaign in
                savedCampaigns.withValue {
                    $0.append(savedCampaign)
                }
            }
        }

        // When
        let outcome = CampaignLoadFeature.Outcome(campaigns: .success([campaign]), sequence: 0)
        await store.send(.campaignsResponse(outcome)) {
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [closedCampaign]
            }
            $0.refreshGate.isHoldingRefreshes = true
        }

        // Then
        await store.receive(\.delegate.contentApplied)
        await store.receive(\.autoCloseResponse) {
            $0.refreshGate.isHoldingRefreshes = false
            $0.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaignsResponse)
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(store.state.campaigns == [closedCampaign])
        #expect(savedCampaigns.value == [closedCampaign])
    }

    /// 驗證注入時區後，隔日載入已過結束日期的開團時自動改為已結束
    ///
    /// - Parameter timeZoneIdentifier: 用來判斷當地日期的時區
    /// - Throws: 時區識別碼或日曆日期無法建立時丟出測試錯誤
    @Test(arguments: ["UTC", "Asia/Taipei", "America/Los_Angeles"])
    func campaignsResponse_注入時區後已過結束日期_自動轉為已結束(timeZoneIdentifier: String) async throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: timeZoneIdentifier))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: TestEnvironment.fixedNow)
        let closeDate = try #require(calendar.date(byAdding: .hour, value: 9, to: today))
        let nextDay = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let now = try #require(calendar.date(byAdding: .hour, value: 1, to: nextDay))
        let campaign = Campaign(
            id: "tz-next-day",
            name: "跨時區隔日團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: closeDate,
            status: .ongoing,
            settledDate: nil,
            notes: ""
        )
        let closedCampaign = Campaign(
            id: "tz-next-day",
            name: "跨時區隔日團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: closeDate,
            status: .closed,
            settledDate: nil,
            notes: ""
        )
        let savedCampaigns = LockIsolated<[Campaign]>([])
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.calendar = calendar
            $0.timeZone = calendar.timeZone
            $0.campaignService.fetchCampaigns = {
                savedCampaigns.value
            }
            $0.campaignService.saveCampaign = { savedCampaign in
                savedCampaigns.withValue {
                    $0.append(savedCampaign)
                }
            }
        }

        // When
        let outcome = CampaignLoadFeature.Outcome(campaigns: .success([campaign]), sequence: 0)
        await store.send(.campaignsResponse(outcome)) {
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [closedCampaign]
            }
            $0.refreshGate.isHoldingRefreshes = true
        }

        // Then
        await store.receive(\.delegate.contentApplied)
        await store.receive(\.autoCloseResponse) {
            $0.refreshGate.isHoldingRefreshes = false
            $0.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaignsResponse)
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(store.state.campaigns == [closedCampaign])
        #expect(savedCampaigns.value == [closedCampaign])
    }

    /// 驗證自動結束寫入失敗時送出自動結單失敗的通知，重新讀取後顯示實際保存的狀態
    @Test
    func campaignsResponse_自動結束寫入失敗_委派失敗並重讀保存內容() async {
        // Given
        let overdue = Campaign.fixture(
            id: "C1",
            name: "過期團",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .ongoing
        )
        let closed = Campaign(
            id: "C1",
            name: "過期團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .closed,
            settledDate: nil,
            notes: ""
        )
        let saves = LockIsolated<[Campaign]>([])
        let failingSave: CampaignService.SaveCampaign = { campaign throws(PersistenceError) in
            saves.withValue {
                $0.append(campaign)
            }
            throw .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "boom"))
        }
        let release = Signal()
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                await release.wait()
                return [overdue]
            }
            $0.campaignService.saveCampaign = failingSave
        }

        // When
        let outcome = CampaignLoadFeature.Outcome(campaigns: .success([overdue]), sequence: 0)
        await store.send(.campaignsResponse(outcome)) {
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [closed]
            }
            $0.refreshGate.isHoldingRefreshes = true
        }

        // Then
        await store.receive(\.delegate.contentApplied)
        await store.receive(\.autoCloseResponse) {
            $0.refreshGate.isHoldingRefreshes = false
            $0.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.delegate.autoCloseFailed)
        release.send()
        await store.receive(\.campaignsResponse) {
            $0.$campaigns.withLock {
                $0 = [overdue]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(store.state.campaigns == [overdue])
        #expect(saves.value == [closed])
    }

    // spectra-scenario: shared-presentation-store / Closing overdue campaigns after a launch
    /// 驗證三筆逾期開團各寫回一次，寫入途中收到的變更通知不重讀，全部寫完後只重新讀取一次
    @Test("三筆逾期開團各寫一次，全部寫完後重讀一次", .timeLimit(.minutes(1)))
    func loadRequested_三筆逾期開團_各寫一次且寫完後重讀一次() async {
        // Given
        let overdue = ["C1", "C2", "C3"].map {
            makeOverdueCampaign(id: $0, status: .ongoing)
        }
        let closed = ["C1", "C2", "C3"].map {
            makeOverdueCampaign(id: $0, status: .closed)
        }
        let stored = LockIsolated(overdue)
        let reads = LockIsolated(0)
        let saved = LockIsolated<[Campaign]>([])
        let gate = WriteGate()
        let changes = FakeLedgerChanges()
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                return stored.value
            }
            $0.campaignService.saveCampaign = { campaign in
                await gate.wait()
                saved.withValue {
                    $0.append(campaign)
                }
                stored.withValue { campaigns in
                    campaigns = campaigns.map { $0.id == campaign.id ? campaign : $0 }
                }
            }
        }
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaignsResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = closed
            }
            $0.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.delegate.contentApplied)

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            _ = $0.refreshGate.requestRefresh(
                sequence: 1,
                currentSequence: 1,
                hasLoaded: true,
                isLoading: false
            )
        }
        #expect(reads.value == 1)
        gate.open()

        // Then
        await store.receive(\.autoCloseResponse) {
            $0.refreshGate.isHoldingRefreshes = false
            $0.refreshGate.beginRead(sequence: 1)
        }
        await store.receive(\.campaignsResponse)
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
        #expect(saved.value == closed)
    }

    // spectra-scenario: shared-presentation-store / Reopening an overdue campaign
    /// 驗證重新讀取到改回進行中的逾期開團時不自動結單，也不寫回
    @Test("改回進行中的逾期開團在重新讀取後不會再被結束", .timeLimit(.minutes(1)))
    func refreshRequested_逾期開團改回進行中_重新讀取後仍是進行中() async {
        // Given
        let closed = makeOverdueCampaign(id: "C1", status: .closed)
        let reopened = makeOverdueCampaign(id: "C1", status: .ongoing)
        let release = Signal()
        let changes = FakeLedgerChanges()
        let initial = CampaignLoadFeatureTestSupport.makeState(campaigns: [closed])
        initial.$hasLoaded.withLock {
            $0 = true
        }
        let store = TestStore(initialState: initial) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.campaignService.fetchCampaigns = {
                await release.wait()
                return [reopened]
            }
        }

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            $0.refreshGate.beginRead(sequence: 1)
        }
        release.send()

        // Then
        await store.receive(\.campaignsResponse) {
            $0.$campaigns.withLock {
                $0 = [reopened]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(store.state.campaigns == [reopened])
    }
}

// MARK: - Private Method

private extension CampaignLoadFeatureAutoCloseTests {

    /// 建立結單日已過的開團
    ///
    /// - Parameters:
    ///   - id: 開團識別值
    ///   - status: 開團狀態
    /// - Returns: 結單日早於測試固定時間的開團
    func makeOverdueCampaign(id: String, status: CampaignStatus) -> Campaign {
        Campaign.fixture(
            id: id,
            name: "過期團 \(id)",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: status
        )
    }
}
