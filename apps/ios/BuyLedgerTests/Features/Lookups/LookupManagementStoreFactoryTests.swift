//
//  LookupManagementStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Observation
import Testing

@testable import BuyLedger

/// `LookupManagementStoreFactory` 的單元測試，涵蓋依種類建立的 handle 與 Preview 的固定資料
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LookupManagementStoreFactoryTests {

    /// 驗證兩種主檔各自建立只列出自己項目的 Store
    ///
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("依主檔種類建立的 handle 只列出自己的項目")
    func make_兩種主檔_各自列出自己的項目() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            _ = try await service.addItem(
                .category,
                LookupItemAddition(name: "服飾", flags: .none)
            )
            _ = try await service.addItem(
                .reconciliationStatus,
                LookupItemAddition(name: "待對帳", flags: .none)
            )
            let factory = LookupManagementStoreFactory(environment: environment)

            // When
            var names: [[String]] = []
            for kind in [LookupManagedKind.category, .reconciliationStatus] {
                let handle = factory.make(kind)
                names.append(await loadedNames(of: handle))
                #expect(handle.close() == [])
            }

            // Then
            #expect(names == [["服飾"], ["待對帳"]])
        }
    }

    /// 驗證建立時還沒讀到主檔，經宿主送出意圖後，返回時畫面值已經是開啟的新增表單
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("建立時還沒讀到主檔，送出新增後畫面值立即是開啟的表單")
    func send_點擊新增_立即開啟表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = LookupManagementStoreFactory(environment: environment).make(.category)
            let initial = handle.host.viewState

            // When
            handle.host.send(
                SharedPresentation.lookups.management.LookupManagementIntent.AddTapped.shared
            )

            // Then
            #expect(initial == .makeSample(hasLoaded: false))
            #expect(handle.host.viewState.form == .addition(.makeSample()))
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的主檔清單，送出意圖不改變內容
    @Test("Preview 的 handle 顯示固定清單")
    func previewValue_固定資料_送出意圖不改變內容() {
        // Given
        let handle = LookupManagementStoreFactory.previewValue.make(.category)

        // When
        handle.host.send(
            SharedPresentation.lookups.management.LookupManagementIntent.AddTapped.shared
        )

        // Then
        #expect(handle.host.viewState == .sample)
        #expect(handle.close() == [])
    }
}

// MARK: - Private Method

private extension LookupManagementStoreFactoryTests {

    /// 等到宿主顯示讀到的項目
    ///
    /// - Parameter handle: 主檔管理頁的 handle
    /// - Returns: 第一次讀到的名稱；超過時間上限而取消時為空陣列
    func loadedNames(of handle: LookupManagementStoreFactory.Handle) async -> [String] {
        let host = handle.host
        let observation = Task { await host.observe {} }
        defer { observation.cancel() }
        let names = Observations { @MainActor in
            host.viewState.names
        }
        for await loaded in names where !loaded.isEmpty {
            return loaded
        }
        return []
    }
}
