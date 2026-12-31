//
//  AppLaunchConfiguratorPreparationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// 資料遷移的準備等啟動設定執行完才開始的單元測試
@Suite(.timeLimit(.hangLimit))
struct AppLaunchConfiguratorPreparationTests {

    /// 驗證啟動設定執行完之前不會要求準備，執行完之後才開始，並依序送出每個關卡
    @Test("啟動設定執行完之前不會開始準備")
    func deferPreparation_啟動設定還沒執行完_執行完才開始準備() async {
        // Given
        let migrationService = FakeMigrationService()
        let started = Signal()
        let configured = Signal()
        let configurator = AppLaunchConfigurator(platform: .unset, mode: .standard)
        let service = configurator.deferPreparation(of: migrationService.service) {
            started.send()
            await configured.wait()
        }

        // When
        let gates = service.prepare()
        await started.wait()
        let countBeforeConfigured = migrationService.preparationCount
        configured.send()
        var received: [MigrationStatus.LaunchGate] = []
        for await gate in gates {
            received.append(gate)
            if gate == .checking {
                migrationService.update(gate: .ready)
            }
        }

        // Then
        #expect(countBeforeConfigured == 0)
        #expect(migrationService.preparationCount == 1)
        #expect(received == [.checking, .ready])
    }

    /// 驗證只延後準備，其他工作立刻送到引擎
    @Test("啟動設定執行完之前仍可送出其他工作")
    func deferPreparation_送出其他工作_立刻送到() {
        // Given
        let migrationService = FakeMigrationService()
        let configured = Signal()
        let configurator = AppLaunchConfigurator(platform: .unset, mode: .standard)
        let service = configurator.deferPreparation(of: migrationService.service) {
            await configured.wait()
        }

        // When
        service.send(.refreshReport)

        // Then
        #expect(migrationService.requests == [.refreshReport])
        #expect(migrationService.preparationCount == 0)
    }
}
