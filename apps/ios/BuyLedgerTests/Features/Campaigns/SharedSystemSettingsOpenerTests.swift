//
//  SharedSystemSettingsOpenerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `SharedSystemSettingsOpener` 的單元測試
@Suite(.timeLimit(.minutes(1)))
struct SharedSystemSettingsOpenerTests {

    /// 驗證呼叫時不等設定頁開啟就返回，開啟仍交給服務完成
    @Test("呼叫後立刻返回，設定頁由服務開啟")
    func open_服務開啟較慢_立刻返回() async {
        // Given
        let released = Signal()
        let opened = Signal()
        let opener = SharedSystemSettingsOpener {
            OpenSettingsService(open: {
                await released.wait()
                opened.send()
            })
        }

        // When
        opener.open()
        released.send()

        // Then
        await opened.wait()
    }

    /// 驗證建立能力時不取用開啟系統設定頁的服務
    @Test("建立時不取用服務")
    func init_建立能力_不取用服務() {
        // Given
        let accessCount = LockIsolated(0)

        // When
        _ = SharedSystemSettingsOpener {
            accessCount.withValue { $0 += 1 }
            return OpenSettingsService(open: {})
        }

        // Then
        #expect(accessCount.value == 0)
    }
}
