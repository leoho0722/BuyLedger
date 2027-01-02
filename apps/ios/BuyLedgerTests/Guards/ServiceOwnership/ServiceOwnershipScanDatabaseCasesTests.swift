//
//  ServiceOwnershipScanDatabaseCasesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation
import Testing

/// 資料庫服務歸屬規則的單元測試，涵蓋取得資料庫的各種寫法與目錄位置下每個功能至多一個服務的限制
struct ServiceOwnershipScanDatabaseCasesTests {

    // spectra-scenario: app-layer-boundaries / A second database-backed service in a feature fails the scan
    /// 驗證取得資料庫的各種寫法與目錄位置下，同一功能的重複資料庫服務名單精確符合預期，系統服務、非程式碼與共用目錄不計入
    ///
    /// - Parameter testCase: 服務宣告片段與字面值違規
    /// - Throws: 掃描沒有適用的服務宣告時丟出 `noServiceDeclarations`
    @Test(arguments: ServiceOwnershipScanDatabaseCasesTests.databaseCases)
    func scan_資料庫服務宣告形式與位置_回傳精確功能與服務清單(testCase: ServiceOwnershipModels.DatabaseCase) throws {
        // Given
        let files = testCase.files

        // When
        let result = try ServiceOwnershipScanner(files: files).scan()

        // Then
        #expect(result.duplicateDatabaseServices == testCase.expected)
        #expect(result.foreignReferences == [])
    }
}

// MARK: - Private Method

private extension ServiceOwnershipScanDatabaseCasesTests {

    /// 資料庫服務數量規則的片段案例，涵蓋以工廠、`init`、跨行參數與擴充檔取得資料庫的寫法，以及不應計數的服務與目錄
    static var databaseCases: [ServiceOwnershipModels.DatabaseCase] {
        let campaign = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/CampaignService.swift",
            typeName: "CampaignService",
            implementation: """
            static func swiftData(database: any BuyLedgerDatabaseProtocol) -> Self { Self() }
            """
        )
        let initializer = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/ExtraCampaignService.swift",
            typeName: "ExtraCampaignService",
            implementation: "init(database: any BuyLedgerDatabaseProtocol) { self.init() }"
        )
        let concrete = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/ExtraCampaignService.swift",
            typeName: "ExtraCampaignService",
            implementation: "init(database: BuyLedgerDatabase) { self.init() }"
        )
        let multiline = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/ExtraCampaignService.swift",
            typeName: "ExtraCampaignService",
            implementation: """
            init(
                database:
                    any BuyLedgerDatabaseProtocol
            ) {
                self.init()
            }
            """
        )
        let bare = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/ExtraCampaignService.swift",
            typeName: "ExtraCampaignService"
        )
        let bareExtension = ServiceOwnershipModels.SourceFile(
            path: "Features/Campaigns/Data/ExtraCampaignService+SwiftData.swift",
            contents: """
            extension ExtraCampaignService {
                init(database: any BuyLedgerDatabaseProtocol) { self.init() }
            }
            """
        )
        let system = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/CalendarReminder/CalendarReminderService.swift",
            typeName: "CalendarReminderService"
        )
        let nonCode = ServiceOwnershipFixtures().serviceSource(
            path: "Features/Campaigns/Data/CalendarReminder/CalendarReminderService.swift",
            typeName: "CalendarReminderService",
            implementation: """
            // init(database: any BuyLedgerDatabaseProtocol)
            static let note = "init(database: BuyLedgerDatabase)"
            """
        )
        let nested = ServiceOwnershipModels.SourceFile(
            path: "Features/Campaigns/Data/CampaignReadComparison.swift",
            contents: """
            struct CampaignReadComparison {
                let database: any BuyLedgerDatabaseProtocol
                struct LegacyCampaignService {}
            }
            """
        )
        let campaignExtension = ServiceOwnershipModels.SourceFile(
            path: "Features/Campaigns/Data/CampaignService+Reminders.swift",
            contents: """
            extension CampaignService {
                static func reminders(database: any BuyLedgerDatabaseProtocol) -> Self { Self() }
            }
            """
        )
        let subfolder = ServiceOwnershipModels.SourceFile(
            path: "Features/Campaigns/Data/Campaign/CampaignService.swift",
            contents: campaign.contents
        )
        let coreFirst = ServiceOwnershipModels.SourceFile(
            path: "Core/Currency/CampaignService.swift",
            contents: campaign.contents
        )
        let coreSecond = ServiceOwnershipModels.SourceFile(
            path: "Core/Currency/ExtraCampaignService.swift",
            contents: concrete.contents
        )
        let appFirst = ServiceOwnershipModels.SourceFile(
            path: "App/Data/CampaignService.swift",
            contents: campaign.contents
        )
        let appSecond = ServiceOwnershipModels.SourceFile(
            path: "App/Data/ExtraCampaignService.swift",
            contents: concrete.contents
        )
        let featureAppFirst = ServiceOwnershipModels.SourceFile(
            path: "Features/App/Data/CampaignService.swift",
            contents: campaign.contents
        )
        let featureAppSecond = ServiceOwnershipModels.SourceFile(
            path: "Features/App/Data/ExtraCampaignService.swift",
            contents: concrete.contents
        )
        let outsideDataFirst = ServiceOwnershipModels.SourceFile(
            path: "Features/Campaigns/CampaignService.swift",
            contents: campaign.contents
        )
        let outsideDataSecond = ServiceOwnershipModels.SourceFile(
            path: "Features/Campaigns/ExtraCampaignService.swift",
            contents: concrete.contents
        )
        let duplicatedCampaignServices = [
            ServiceOwnershipModels.DatabaseViolation(
                feature: "Campaigns",
                services: ["CampaignService", "ExtraCampaignService"]
            ),
        ]
        return [
            ServiceOwnershipModels.DatabaseCase(
                files: [campaign, initializer],
                expected: duplicatedCampaignServices
            ),
            ServiceOwnershipModels.DatabaseCase(
                files: [campaign, concrete],
                expected: duplicatedCampaignServices
            ),
            ServiceOwnershipModels.DatabaseCase(
                files: [campaign, multiline],
                expected: duplicatedCampaignServices
            ),
            ServiceOwnershipModels.DatabaseCase(
                files: [campaign, bare, bareExtension],
                expected: duplicatedCampaignServices
            ),
            ServiceOwnershipModels.DatabaseCase(
                files: [subfolder, initializer],
                expected: duplicatedCampaignServices
            ),
            ServiceOwnershipModels.DatabaseCase(files: [campaign, system], expected: []),
            ServiceOwnershipModels.DatabaseCase(files: [campaign, nonCode], expected: []),
            ServiceOwnershipModels.DatabaseCase(files: [campaign, nested], expected: []),
            ServiceOwnershipModels.DatabaseCase(files: [campaign, campaignExtension], expected: []),
            ServiceOwnershipModels.DatabaseCase(files: [coreFirst, coreSecond], expected: []),
            ServiceOwnershipModels.DatabaseCase(files: [appFirst, appSecond], expected: []),
            ServiceOwnershipModels.DatabaseCase(
                files: [featureAppFirst, featureAppSecond],
                expected: [
                    ServiceOwnershipModels.DatabaseViolation(
                        feature: "App",
                        services: ["CampaignService", "ExtraCampaignService"]
                    ),
                ]
            ),
            ServiceOwnershipModels.DatabaseCase(
                files: [outsideDataFirst, outsideDataSecond],
                expected: []
            ),
        ]
    }
}
