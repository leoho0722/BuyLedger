//
//  ActiveWindowTrackerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `ActiveWindowTracker` 的單元測試，涵蓋兩個視窗並排時哪一個算正在使用
@MainActor
struct ActiveWindowTrackerTests {

    /// 代表第一個視窗的物件
    private let firstWindow = ActiveWindowTracker()

    /// 代表第二個視窗的物件
    private let secondWindow = ActiveWindowTracker()

    /// 驗證最後進入使用中的視窗才算正在使用
    @Test("最後進入使用中的視窗才算正在使用")
    func isActive_兩個視窗都在前景_最後使用的才算() {
        // Given
        let tracker = ActiveWindowTracker()
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .active)

        // When
        tracker.updateScenePhase(of: ObjectIdentifier(secondWindow), to: .active)

        // Then
        #expect(!tracker.isActive(ObjectIdentifier(firstWindow)))
        #expect(tracker.isActive(ObjectIdentifier(secondWindow)))
    }

    /// 驗證切回第一個視窗後由它接手，順序不會重複累積
    @Test("切回前一個視窗後由它接手")
    func updateScenePhase_切回前一個視窗_由它接手() {
        // Given
        let tracker = ActiveWindowTracker()
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .active)
        tracker.updateScenePhase(of: ObjectIdentifier(secondWindow), to: .active)

        // When
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .active)
        let isFirstActive = tracker.isActive(ObjectIdentifier(firstWindow))
        tracker.remove(ObjectIdentifier(firstWindow))

        // Then
        #expect(isFirstActive)
        #expect(!tracker.isActive(ObjectIdentifier(firstWindow)))
        #expect(tracker.isActive(ObjectIdentifier(secondWindow)))
    }

    /// 驗證短暫的非使用中不改變順序，例如下拉通知中心
    @Test("短暫的非使用中不改變順序")
    func updateScenePhase_短暫非使用中_順序不變() {
        // Given
        let tracker = ActiveWindowTracker()
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .active)

        // When
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .inactive)

        // Then
        #expect(tracker.isActive(ObjectIdentifier(firstWindow)))
    }

    /// 驗證進入背景的視窗不算，由還在前景的另一個接手
    @Test("進入背景後由還在前景的視窗接手")
    func updateScenePhase_進入背景_由另一個視窗接手() {
        // Given
        let tracker = ActiveWindowTracker()
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .active)
        tracker.updateScenePhase(of: ObjectIdentifier(secondWindow), to: .active)

        // When
        tracker.updateScenePhase(of: ObjectIdentifier(secondWindow), to: .background)

        // Then
        #expect(tracker.isActive(ObjectIdentifier(firstWindow)))
    }

    /// 驗證從來沒有進入使用中的視窗不算
    @Test("從來沒有進入使用中的視窗不算")
    func isActive_沒有進入過使用中_不算() {
        // Given
        let tracker = ActiveWindowTracker()

        // When
        tracker.updateScenePhase(of: ObjectIdentifier(firstWindow), to: .inactive)

        // Then
        #expect(!tracker.isActive(ObjectIdentifier(firstWindow)))
    }
}
