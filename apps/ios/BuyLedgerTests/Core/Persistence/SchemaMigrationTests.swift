//
//  SchemaMigrationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/30.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `BuyLedgerMigrationPlan` 的單元測試，涵蓋 V15 至 V19 的遷移、V18 費用資料回填、V19 移除舊欄位與補救回填，以及同版本資料庫開啟
struct SchemaMigrationTests {

    // MARK: - Properties

    /// 三張範例訂單：A 與 B 是蝦皮的信用卡訂單，C 是最近的 IG 銀行轉帳訂單且費率都為 0
    private let migratedValueOrders: [ShadowOrderFields] = [
        ShadowOrderFields(
            id: "A",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02")
        ),
        ShadowOrderFields(
            id: "B",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.06"),
            paymentFeeRate: Decimal.literal("0.025")
        ),
        ShadowOrderFields(
            id: "C",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 2),
            orderSource: "IG",
            paymentMethod: "銀行轉帳"
        ),
    ]

    /// 三張範例訂單用到的訂單來源與付款方式，主檔都已存在且付款方式旗標全關
    private let migratedValueLookups = ShadowLookupRows(
        orderSourceNames: ["蝦皮", "IG"],
        paymentMethods: [
            ShadowPaymentMethod(name: "信用卡"),
            ShadowPaymentMethod(name: "銀行轉帳"),
        ]
    )

    /// 訂單 A 遷移後的費用清單，依刷卡 0.015、平台 0.05、金流 0.02 建立三筆
    private let orderAFeeEntries: [PersistedFeeEntry] = [
        FeeBackfillRecordsTestSupport.cardFeeEntry("0.015"),
        FeeBackfillRecordsTestSupport.platformFeeEntry("0.05"),
        FeeBackfillRecordsTestSupport.paymentFeeEntry("0.02"),
    ]

    /// 訂單 D：用到的 IG 與街口支付都不在主檔，且只有刷卡費率
    private let unlistedNamesOrder = ShadowOrderFields(
        id: "D",
        date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 7, day: 1),
        orderSource: "IG",
        paymentMethod: "街口支付",
        cardFeeRate: Decimal.literal("0.015")
    )

    /// 訂單 D 遷移後補建的訂單來源設定：IG 沒有費用，只接受沒有費用的街口支付
    private let unlistedNamesOrderSources: [String: MigratedOrderSource] = [
        "IG": MigratedOrderSource(
            fees: [],
            acceptedPaymentMethods: [
                PersistedAcceptedPaymentMethod(paymentMethodName: "街口支付", fees: []),
            ]
        ),
    ]

    // spectra-scenario: schema-migration-plan / Retained shadows do not read a domain type
    // spectra-scenario: schema-migration-plan / Reconciliation-status rename migration preserves values
    /// 驗證 V15 升至 V16 後，對帳狀態與對帳主檔都保留；遷移計畫只到 V16，不含之後的階段
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；遷移後筆數不是 2 時由 `#require` 丟出
    @Test
    func stages_V15資料庫升至V16_保留對帳狀態與主檔() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x10])
        let masterNames = ["待對帳", "對帳成功", "對帳失敗"]
        try seedV15Store(
            at: storeURL,
            photo: photo,
            reconciliationStatuses: ["對帳成功", "待對帳"],
            masterNames: masterNames
        )

        // When
        // 目標版本是 V16，讀回時要用 V16 的凍結型別
        let migrated = try fetchV16Orders(at: storeURL, migrationPlan: MigrationPlanThroughV16.self)

        // Then
        let statuses = try fetchReconciliationStatuses(
            at: storeURL,
            versionedSchema: BuyLedgerSchemaV16.self,
            migrationPlan: MigrationPlanThroughV16.self
        )
        try #require(migrated.count == 2)
        let ordersByID = Dictionary(migrated.map { ($0.id, $0) }) { first, _ in first }
        #expect(ordersByID["BL-V15-000"]?.reconciliationStatus == "對帳成功")
        #expect(ordersByID["BL-V15-001"]?.reconciliationStatus == "待對帳")
        #expect(statuses.sorted() == masterNames.sorted())
    }

    // spectra-scenario: schema-migration-plan / Retained shadows do not read a domain type
    /// 驗證 V16 資料庫以 V16 schema 重新開啟後，陣列欄位、對帳狀態與照片都保留
    ///
    /// - Throws: 暫存 store 建立、資料寫入或讀取失敗時丟出錯誤；讀回筆數不是 1 時由 `#require` 丟出
    @Test
    func schemas_V16資料庫以V16開啟_讀回陣列欄位對帳狀態與照片() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x10])
        do {
            let container = try makeContainer(
                versionedSchema: BuyLedgerSchemaV16.self,
                migrationPlan: nil,
                url: storeURL
            )
            let context = ModelContext(container)
            context.insert(makeV16Order(ShadowOrderFields(id: "BL-V16-001", photos: [photo])))
            try context.save()
        }

        // When
        let reopened = try fetchV16Orders(at: storeURL, migrationPlan: BuyLedgerMigrationPlan.self)

        // Then
        try #require(reopened.count == 1)
        let order = try #require(reopened.first)
        #expect(order.id == "BL-V16-001")
        #expect(order.categories == ["美妝", "服飾"])
        #expect(order.campaignNames == ["春團", "夏團"])
        #expect(order.mergedSourceIDs == ["BL-SRC-001", "BL-SRC-002"])
        #expect(order.reconciliationStatus == "對帳成功")
        #expect(order.photos == [photo])
    }

    /// 驗證以真實 bootstrap 重開 V19 資料庫後，狀態維持正常，陣列欄位與照片都保留
    ///
    /// - Throws: 暫存 store 建立、資料寫入或讀取失敗時丟出錯誤；開啟狀態不是 `.healthy` 或讀回筆數不是 1 時由 `#require` 丟出
    @Test
    func makeBootstrapForTesting_V19資料庫重新開啟_維持正常狀態並保留陣列欄位與照片() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x10])
        do {
            let bootstrap = TestContainerCreationLock.withLock {
                PersistenceContainer.makeBootstrapForTesting(storeURL: storeURL)
            }
            try #require(bootstrap.status == .healthy)
            let context = ModelContext(bootstrap.container)
            context.insert(
                OrderRecord(
                    order: makeOrder(
                        id: "BL-V19-001",
                        photos: [photo],
                        reconciliationStatus: "對帳成功"
                    )
                )
            )
            try context.save()
        }

        // When
        let reopened = TestContainerCreationLock.withLock {
            PersistenceContainer.makeBootstrapForTesting(storeURL: storeURL)
        }

        // Then
        let reopenedContext = ModelContext(reopened.container)
        let orders = try reopenedContext.fetch(FetchDescriptor<OrderRecord>())
        try #require(reopened.status == .healthy)
        try #require(orders.count == 1)
        let order = try #require(orders.first)
        #expect(order.id == "BL-V19-001")
        #expect(order.categories == ["美妝", "服飾"])
        #expect(order.campaignNames == ["春團", "夏團"])
        #expect(order.mergedSourceIDs == ["BL-SRC-001", "BL-SRC-002"])
        #expect(order.reconciliationStatus == "對帳成功")
        #expect(order.photos == [photo])
    }

    /// 驗證 V15 與 V16 保留兩種同步實體，V17 至 V19 的模型清單則排除它們
    ///
    /// - Parameter scenario: 要讀取的 schema 版本，以及是否應包含同步實體
    @Test(arguments: [
        SchemaModelCase(versionedSchema: BuyLedgerSchemaV15.self, hasSyncEntities: true),
        SchemaModelCase(versionedSchema: BuyLedgerSchemaV16.self, hasSyncEntities: true),
        SchemaModelCase(versionedSchema: BuyLedgerSchemaV17.self, hasSyncEntities: false),
        SchemaModelCase(versionedSchema: BuyLedgerSchemaV18.self, hasSyncEntities: false),
        SchemaModelCase(versionedSchema: BuyLedgerSchemaV19.self, hasSyncEntities: false),
    ])
    func models_各版本資料模型_依版本包含或排除同步實體(scenario: SchemaModelCase) {
        // Given
        let syncMetaModelName = "SyncMeta"
        let syncQueueItemModelName = "SyncQueueItem"

        // When
        let modelNames = scenario.versionedSchema.models.map { String(describing: $0) }

        // Then
        #expect(modelNames.contains { $0.contains(syncMetaModelName) } == scenario.hasSyncEntities)
        #expect(
            modelNames.contains { $0.contains(syncQueueItemModelName) } == scenario.hasSyncEntities
        )
    }

    // spectra-scenario: schema-migration-plan / Retained shadows do not read a domain type / versions locked after this change
    /// 驗證遷移計畫依序為 V15 (下限)、V16 至 V18 (保留)、V19 (目標)，每個版本的訂單、訂單來源與付款方式實體各自對應頂層型別或凍結型別
    ///
    /// - Parameter scenario: 受測版本、它在遷移計畫中的位置，以及使用頂層型別的實體
    /// - Throws: 遷移計畫的版本數不是 5 時由 `#require` 丟出
    @Test(arguments: [
        SchemaRoleCase(schema: BuyLedgerSchemaV15.self, planIndex: 0, topLevelEntityNames: []),
        SchemaRoleCase(schema: BuyLedgerSchemaV16.self, planIndex: 1, topLevelEntityNames: []),
        SchemaRoleCase(schema: BuyLedgerSchemaV17.self, planIndex: 2, topLevelEntityNames: []),
        SchemaRoleCase(
            schema: BuyLedgerSchemaV18.self,
            planIndex: 3,
            topLevelEntityNames: ["OrderSourceRecord"]
        ),
        SchemaRoleCase(
            schema: BuyLedgerSchemaV19.self,
            planIndex: 4,
            topLevelEntityNames: ["OrderRecord", "OrderSourceRecord", "PaymentMethodRecord"]
        ),
    ])
    func models_各版本訂單與主檔實體_逐實體對應頂層型別或凍結型別(scenario: SchemaRoleCase) throws {
        // Given
        let topLevelTypes: [String: any PersistentModel.Type] = [
            "OrderRecord": OrderRecord.self,
            "OrderSourceRecord": OrderSourceRecord.self,
            "PaymentMethodRecord": PaymentMethodRecord.self,
        ]

        // When
        let models = scenario.schema.models
        let modelIDs = Set(models.map { ObjectIdentifier($0) })
        let modelNames = models.map { String(describing: $0) }
        let planIDs = BuyLedgerMigrationPlan.schemas.map { ObjectIdentifier($0) }

        // Then
        try #require(planIDs.count == 5)
        #expect(planIDs[scenario.planIndex] == ObjectIdentifier(scenario.schema))
        for (name, type) in topLevelTypes {
            let comment: Comment = "\(name) 實體的型別來源與該版本的角色不符"
            let isTopLevel = scenario.topLevelEntityNames.contains(name)
            #expect(modelIDs.contains(ObjectIdentifier(type)) == isTopLevel, comment)
            #expect(modelNames.contains(name), comment)
        }
    }

    // spectra-scenario: schema-migration-plan / Retained shadows do not read a domain type
    /// 驗證 V16 升至 V17 後，訂單照片與對帳狀態主檔都保留；遷移計畫只到 V17，不含之後的階段
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；遷移後筆數不是 2 時由 `#require` 丟出
    @Test
    func stages_V16資料庫升至V17_保留訂單照片與對帳主檔() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        let photoA = Data([0xFF, 0xD8, 0xFF, 0xE0, 0xA1])
        let photoB = Data([0xFF, 0xD8, 0xFF, 0xE0, 0xB2])
        let masterNames = ["待對帳", "對帳成功", "對帳失敗"]
        try seedV16Store(
            at: storeURL,
            orderPhotos: [
                "BL-V16-000": [photoA],
                "BL-V16-001": [photoA, photoB],
            ],
            masterNames: masterNames
        )

        // When
        let migrated = try fetchV17Orders(at: storeURL, migrationPlan: MigrationPlanThroughV17.self)

        // Then
        let statuses = try fetchReconciliationStatuses(
            at: storeURL,
            versionedSchema: BuyLedgerSchemaV17.self,
            migrationPlan: MigrationPlanThroughV17.self
        )
        try #require(migrated.count == 2)
        let ordersByID = Dictionary(migrated.map { ($0.id, $0) }) { first, _ in first }
        #expect(ordersByID["BL-V16-000"]?.categories == ["美妝", "服飾"])
        #expect(ordersByID["BL-V16-000"]?.campaignNames == ["春團", "夏團"])
        #expect(ordersByID["BL-V16-000"]?.mergedSourceIDs == ["BL-SRC-001", "BL-SRC-002"])
        #expect(ordersByID["BL-V16-000"]?.reconciliationStatus == "對帳成功")
        #expect(ordersByID["BL-V16-001"]?.reconciliationStatus == "對帳成功")
        #expect(ordersByID["BL-V16-000"]?.photos == [photoA])
        #expect(ordersByID["BL-V16-001"]?.photos == [photoA, photoB])
        #expect(statuses.sorted() == masterNames.sorted())
    }

    // spectra-scenario: schema-migration-plan / Reconciliation-status rename migration preserves values
    /// 驗證 V15 經 V16 升至 V17 後，對帳狀態、照片與對帳主檔都保留；遷移計畫只到 V17，不含之後的階段
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；遷移後筆數不是 2 時由 `#require` 丟出
    @Test
    func stages_V15資料庫升至V17_保留對帳狀態照片與主檔() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x10])
        let masterNames = ["待對帳", "對帳成功", "對帳失敗"]
        try seedV15Store(
            at: storeURL,
            photo: photo,
            reconciliationStatuses: ["對帳成功", "待對帳"],
            masterNames: masterNames
        )

        // When
        let migrated = try fetchV17Orders(at: storeURL, migrationPlan: MigrationPlanThroughV17.self)

        // Then
        let statuses = try fetchReconciliationStatuses(
            at: storeURL,
            versionedSchema: BuyLedgerSchemaV17.self,
            migrationPlan: MigrationPlanThroughV17.self
        )
        try #require(migrated.count == 2)
        let ordersByID = Dictionary(migrated.map { ($0.id, $0) }) { first, _ in first }
        #expect(ordersByID["BL-V15-000"]?.reconciliationStatus == "對帳成功")
        #expect(ordersByID["BL-V15-001"]?.reconciliationStatus == "待對帳")
        #expect(ordersByID["BL-V15-000"]?.photos == [photo])
        #expect(ordersByID["BL-V15-001"]?.photos == [photo])
        #expect(ordersByID["BL-V15-000"]?.categories == ["美妝", "服飾"])
        #expect(ordersByID["BL-V15-000"]?.campaignNames == ["春團", "夏團"])
        #expect(statuses.sorted() == masterNames.sorted())
    }

    /// 驗證同版本 schema 新增單欄索引後，不經遷移直接開啟，且既有資料保留
    ///
    /// - Throws: 暫存 store 建立、資料寫入、索引 schema 開啟或資料讀取失敗時丟出錯誤；讀回筆數不是 1 時由 `#require` 丟出
    @Test
    func init_同版本schema加單欄索引_直接開啟並保留資料() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        do {
            let originalContainer = try makeContainer(
                versionedSchema: IndexAdditionNoIndexSchema.self,
                migrationPlan: nil,
                url: storeURL
            )
            let originalContext = ModelContext(originalContainer)
            originalContext.insert(
                IndexAdditionNoIndexSchema.ProbeRecord(identifier: "probe-001", label: "無索引時期寫入")
            )
            try originalContext.save()
        }

        // When
        // 新增索引不需要遷移計畫，直接用新 schema 開啟
        let indexedContainer = try makeContainer(
            versionedSchema: IndexAdditionIndexedSchema.self,
            migrationPlan: nil,
            url: storeURL
        )

        // Then
        let indexedContext = ModelContext(indexedContainer)
        let probes = try indexedContext.fetch(
            FetchDescriptor<IndexAdditionIndexedSchema.ProbeRecord>()
        )
        try #require(probes.count == 1)
        let probe = try #require(probes.first)
        #expect(probe.identifier == "probe-001")
        #expect(probe.label == "無索引時期寫入")
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration
    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證 V17 的範例表三筆訂單升至 V18 後，建立三個費用項目，蝦皮取最近訂單 B 的費率，IG 沒有費用
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤
    @Test
    func stages_V17範例表三筆訂單升至V18_費用項目與訂單來源設定符合範例表() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(at: storeURL, orders: migratedValueOrders, lookups: migratedValueLookups)

        // When
        let store = try fetchMigratedV18Store(
            at: storeURL,
            migrationPlan: MigrationPlanThroughV18.self
        )

        // Then
        #expect(store.feeItems == backfilledFeeItems(cardDefaultValue: 0))
        #expect(
            store.orderSources["蝦皮"] == MigratedOrderSource(
                fees: [PersistedFeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.06"))],
                acceptedPaymentMethods: [
                    PersistedAcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            PersistedFeeItemValue(
                                feeItemName: "金流手續費",
                                value: Decimal.literal("0.025")
                            ),
                        ]
                    ),
                ]
            )
        )
        #expect(
            store.orderSources["IG"] == MigratedOrderSource(
                fees: [],
                acceptedPaymentMethods: [
                    PersistedAcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
                ]
            )
        )
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration
    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證 V17 的範例表三筆訂單升至 V18 後，每張訂單依自己的費率建立費用清單，費率為 0 的訂單 C 沒有費用
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤
    @Test
    func stages_V17範例表三筆訂單升至V18_訂單依自己的費率建立費用清單() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(at: storeURL, orders: migratedValueOrders, lookups: migratedValueLookups)

        // When
        let store = try fetchMigratedV18Store(
            at: storeURL,
            migrationPlan: MigrationPlanThroughV18.self
        )

        // Then
        #expect(store.orders["A"]?.feeEntries == orderAFeeEntries)
        #expect(
            store.orders["B"]?.feeEntries == [
                FeeBackfillRecordsTestSupport.cardFeeEntry("0.015"),
                FeeBackfillRecordsTestSupport.platformFeeEntry("0.06"),
                FeeBackfillRecordsTestSupport.paymentFeeEntry("0.025"),
            ]
        )
        #expect(store.orders["C"]?.feeEntries == [])
    }

    // spectra-scenario: schema-migration-plan / Names used only by orders get records
    /// 驗證 V17 的訂單 D 用到主檔沒有的 IG 與街口支付時，升至 V18 後補建兩筆主檔記錄，且訂單 D 只多了費用清單
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤
    @Test
    func stages_V17訂單使用主檔沒有的名稱升至V18_補建訂單來源與付款方式記錄() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(at: storeURL, orders: [unlistedNamesOrder], lookups: ShadowLookupRows())

        // When
        let store = try fetchMigratedV18Store(
            at: storeURL,
            migrationPlan: MigrationPlanThroughV18.self
        )

        // Then
        #expect(store.orderSources == unlistedNamesOrderSources)
        #expect(store.paymentMethods == ["街口支付": PaymentMethodFlags.none])
        #expect(
            store.orders["D"] == MigratedV18Order(
                orderSource: "IG",
                paymentMethod: "街口支付",
                isCashOnDelivery: true,
                cardFeeRate: Decimal.literal("0.015"),
                platformFeeRate: 0,
                paymentFeeRate: 0,
                feeEntries: [FeeBackfillRecordsTestSupport.cardFeeEntry("0.015")]
            )
        )
    }

    // spectra-scenario: schema-migration-plan / The old fields are kept at V18
    /// 驗證 V17 的訂單 A 升至 V18 後，三個舊費率欄位與貨到付款欄位仍保留原值
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；讀不到訂單 A 時由 `#require` 丟出
    @Test
    func stages_V17範例表三筆訂單升至V18_保留舊費率欄位與貨到付款欄位() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(at: storeURL, orders: migratedValueOrders, lookups: migratedValueLookups)

        // When
        let store = try fetchMigratedV18Store(
            at: storeURL,
            migrationPlan: MigrationPlanThroughV18.self
        )

        // Then
        let orderA = try #require(store.orders["A"])
        #expect(orderA.cardFeeRate == Decimal.literal("0.015"))
        #expect(orderA.platformFeeRate == Decimal.literal("0.05"))
        #expect(orderA.paymentFeeRate == Decimal.literal("0.02"))
        #expect(orderA.isCashOnDelivery)
    }

    // spectra-scenario: schema-migration-plan / A fresh store starts without fee configuration
    /// 驗證全新的 V19 store 沒有任何費用項目，新增的訂單來源也沒有費用與接受的付款方式
    ///
    /// - Throws: 暫存 store 建立、資料寫入或讀取失敗時丟出錯誤；讀不到新增的訂單來源時由 `#require` 丟出
    @Test
    func init_全新store開在V19_費用項目為空且新增的訂單來源沒有費用設定() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        // When
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV19.self,
            migrationPlan: BuyLedgerMigrationPlan.self,
            url: storeURL
        )
        let context = ModelContext(container)
        context.insert(OrderSourceRecord(name: "蝦皮"))
        try context.save()

        // Then
        let feeItems = try context.fetch(FetchDescriptor<FeeItemRecord>())
        let orderSources = try context.fetch(FetchDescriptor<OrderSourceRecord>())
        #expect(feeItems.isEmpty)
        try #require(orderSources.count == 1)
        let orderSource = try #require(orderSources.first)
        #expect(orderSource.fees.isEmpty)
        #expect(orderSource.acceptedPaymentMethods.isEmpty)
    }

    // spectra-scenario: schema-migration-plan / Orders survive floor-to-target migration
    // spectra-scenario: schema-migration-plan / Orders survive floor-to-target migration / an order and its master data survive V15 to V19 migration
    /// 驗證 V15 帶主檔資料列升至 V19 後，主檔記錄與付款方式旗標都保留，貨到付款旗標開啟的付款方式資料列仍在，訂單的照片位元組與費用以外的欄位也不變
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；遷移後的訂單筆數不是 1 時由 `#require` 丟出
    @Test
    func stages_V15帶主檔資料列升至V19_保留訂單來源與付款方式記錄與旗標() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x10])
        try seedV15Store(
            at: storeURL,
            photo: photo,
            reconciliationStatuses: ["對帳成功"],
            masterNames: ["對帳成功"],
            lookups: ShadowLookupRows(
                orderSourceNames: ["蝦皮", "IG"],
                paymentMethods: [
                    ShadowPaymentMethod(name: "無卡", isCardless: true),
                    ShadowPaymentMethod(name: "匯款", isBankTransfer: true),
                    ShadowPaymentMethod(name: "信用卡"),
                    ShadowPaymentMethod(name: "貨到付款", isCashOnDelivery: true),
                ]
            )
        )

        // When
        let store = try fetchMigratedStore(at: storeURL)

        // Then
        let cardlessFlags = PaymentMethodFlags(isCardless: true, isBankTransfer: false)
        let bankTransferFlags = PaymentMethodFlags(isCardless: false, isBankTransfer: true)
        #expect(store.orderSources["蝦皮"] != nil)
        #expect(store.orderSources["IG"] != nil)
        #expect(store.paymentMethods["無卡"] == cardlessFlags)
        #expect(store.paymentMethods["匯款"] == bankTransferFlags)
        #expect(store.paymentMethods["信用卡"] == PaymentMethodFlags.none)
        #expect(store.paymentMethods["貨到付款"] == PaymentMethodFlags.none)
        try #require(store.orderContents.count == 1)
        #expect(
            store.orderContents["BL-V15-000"] == MigratedOrderContent(
                customer: LedgerCustomer(name: "測試客戶", initials: "VX", tier: .regular),
                categories: ["美妝", "服飾"],
                campaignNames: ["春團", "夏團"],
                mergedSourceIDs: ["BL-SRC-001", "BL-SRC-002"],
                reconciliationStatus: "對帳成功",
                photos: [photo]
            )
        )
    }

    // spectra-scenario: schema-migration-plan / The carried entries survive the removal of the old fields
    /// 驗證 V17 的訂單 A 升至 V19 後，三筆費用清單依原費率保留，目標 schema 的訂單與付款方式實體都沒有舊費率與貨到付款欄位
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；讀不到訂單實體時由 `#require` 丟出
    @Test
    func stages_V17訂單A升至V19_費用清單保留且目標schema已無舊欄位() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(
            at: storeURL,
            orders: [migratedValueOrders[0]],
            lookups: ShadowLookupRows(
                orderSourceNames: ["蝦皮"],
                paymentMethods: [ShadowPaymentMethod(name: "信用卡")]
            )
        )
        let removedOrderAttributeNames: Set<String> = [
            "cardFeeRate",
            "platformFeeRate",
            "paymentFeeRate",
            "isCashOnDelivery",
        ]

        // When
        let store = try fetchMigratedStore(at: storeURL)

        // Then
        let targetSchema = Schema(versionedSchema: BuyLedgerSchemaV19.self)
        let orderEntity = try #require(targetSchema.entities.first { $0.name == "OrderRecord" })
        let paymentMethodEntity = try #require(
            targetSchema.entities.first { $0.name == "PaymentMethodRecord" }
        )
        let orderAttributeNames = Set(orderEntity.attributes.map(\.name))
        let paymentMethodAttributeNames = Set(paymentMethodEntity.attributes.map(\.name))
        #expect(
            store.orders["A"] == MigratedOrder(
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                feeEntries: orderAFeeEntries
            )
        )
        #expect(orderAttributeNames.isDisjoint(with: removedOrderAttributeNames))
        #expect(!paymentMethodAttributeNames.contains("isCashOnDelivery"))
    }

    // spectra-scenario: schema-migration-plan / An interrupted backfill is completed before the old fields are removed
    /// 驗證回填中斷、只剩 V18 形狀的 store 升至 V19 後，補完費用項目、缺少的主檔記錄與訂單費用清單，結果與從 V17 升級相同
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；中斷的 V18 store 不符前提時由 `#require` 丟出
    /// - Note: 中斷的 V18 store 由 V17 store 經沒有 `didMigrate` 的測試計畫產生；訂單 D 用到的名稱都不在主檔，
    ///   所以 `willMigrate` 也會補建付款方式記錄
    @Test
    func stages_V18回填中斷的store升至V19_補完回填且結果與從V17升級相同() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(at: storeURL, orders: [unlistedNamesOrder], lookups: ShadowLookupRows())
        let interrupted = try fetchMigratedV18Store(
            at: storeURL,
            migrationPlan: MigrationPlanV18WithoutBackfill.self
        )
        try #require(interrupted.feeItems.isEmpty)
        try #require(interrupted.orders["D"]?.feeEntries == [])
        try #require(interrupted.orders["D"]?.cardFeeRate == Decimal.literal("0.015"))

        // When
        let store = try fetchMigratedStore(at: storeURL)

        // Then
        #expect(store.feeItems == backfilledFeeItems(cardDefaultValue: Decimal.literal("0.015")))
        #expect(store.orderSources == unlistedNamesOrderSources)
        #expect(store.paymentMethods == ["街口支付": PaymentMethodFlags.none])
        #expect(
            store.orders["D"] == MigratedOrder(
                orderSource: "IG",
                paymentMethod: "街口支付",
                feeEntries: [FeeBackfillRecordsTestSupport.cardFeeEntry("0.015")]
            )
        )
    }

    // spectra-scenario: schema-migration-plan / An interrupted backfill is completed before the old fields are removed
    /// 驗證回填中斷且每張訂單的費率都是 0 的 V18 store 升至 V19 後，仍補上三個費用項目與訂單來源設定，訂單沒有費用清單
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤；中斷的 V18 store 不符前提時由 `#require` 丟出
    @Test
    func stages_V18回填中斷且費率全為零的store升至V19_補上費用項目且訂單沒有費用清單() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV17Store(
            at: storeURL,
            orders: [
                ShadowOrderFields(
                    id: "E",
                    date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
                    orderSource: "蝦皮",
                    paymentMethod: "信用卡"
                ),
                ShadowOrderFields(
                    id: "F",
                    date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 2),
                    orderSource: "IG",
                    paymentMethod: "銀行轉帳"
                ),
            ],
            lookups: ShadowLookupRows()
        )
        let interrupted = try fetchMigratedV18Store(
            at: storeURL,
            migrationPlan: MigrationPlanV18WithoutBackfill.self
        )
        try #require(interrupted.feeItems.isEmpty)
        try #require(interrupted.orders.count == 2)

        // When
        let store = try fetchMigratedStore(at: storeURL)

        // Then
        #expect(store.feeItems == backfilledFeeItems(cardDefaultValue: 0))
        #expect(
            store.orderSources == [
                "蝦皮": MigratedOrderSource(
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
                "IG": MigratedOrderSource(
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
                    ]
                ),
            ]
        )
        #expect(
            store.paymentMethods == [
                "信用卡": PaymentMethodFlags.none,
                "銀行轉帳": PaymentMethodFlags.none,
            ]
        )
        #expect(store.orders["E"]?.feeEntries == [])
        #expect(store.orders["F"]?.feeEntries == [])
    }

    // spectra-scenario: schema-migration-plan / A store that already has fee items is not backfilled again
    /// 驗證已有一個費用項目的 V18 store 升至 V19 後不重跑回填：有費率但費用清單為空的訂單、沒有設定的訂單來源、不在主檔的名稱與費用項目的筆數都維持原樣
    ///
    /// - Throws: 暫存 store 建立、遷移或資料讀取失敗時丟出錯誤
    /// - Note: 這些缺口都是重跑回填會改動的地方，誤重跑時測試會失敗
    @Test
    func stages_V18已有費用項目的store升至V19_不重跑回填且缺口維持原樣() throws {
        // Given
        let storeURL = try makeTemporaryStoreURL()
        defer {
            removeStore(at: storeURL)
        }

        try seedV18Store(
            at: storeURL,
            orders: [
                migratedValueOrders[0],
                ShadowOrderFields(
                    id: "Z",
                    date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 7, day: 1),
                    orderSource: "IG",
                    paymentMethod: "街口支付",
                    cardFeeRate: Decimal.literal("0.01")
                ),
            ],
            lookups: ShadowLookupRows(
                orderSourceNames: ["蝦皮"],
                paymentMethods: [ShadowPaymentMethod(name: "信用卡")]
            ),
            feeItems: [
                FeeBackfillRecordsTestSupport.FeeItemContent(
                    name: "運費補貼",
                    calculation: "fixedAmount",
                    rateBase: "chargedAmount",
                    rounding: "unrounded",
                    defaultValue: 20,
                    appliesToNewOrders: false
                ),
            ]
        )

        // When
        let store = try fetchMigratedStore(at: storeURL)

        // Then
        #expect(
            store.feeItems == [
                "運費補貼": MigratedFeeItem(
                    calculation: "fixedAmount",
                    rateBase: "chargedAmount",
                    rounding: "unrounded",
                    defaultValue: 20,
                    appliesToNewOrders: false
                ),
            ]
        )
        #expect(
            store.orderSources == [
                "蝦皮": MigratedOrderSource(fees: [], acceptedPaymentMethods: []),
            ]
        )
        #expect(store.paymentMethods == ["信用卡": PaymentMethodFlags.none])
        #expect(
            store.orders == [
                "A": MigratedOrder(orderSource: "蝦皮", paymentMethod: "信用卡", feeEntries: []),
                "Z": MigratedOrder(orderSource: "IG", paymentMethod: "街口支付", feeEntries: []),
            ]
        )
    }
}

// MARK: - Nested Types

extension SchemaMigrationTests {

    /// 各 schema 版本的模型清單案例，指定同步實體的包含契約
    struct SchemaModelCase: Sendable {

        /// 受測的凍結 schema 版本
        let versionedSchema: any VersionedSchema.Type

        /// 該版本是否應同時包含兩種同步實體
        let hasSyncEntities: Bool
    }

    /// 各 schema 版本在遷移計畫中的角色案例，指定訂單、訂單來源與付款方式實體各用頂層型別或凍結型別
    struct SchemaRoleCase: Sendable {

        /// 受測的 schema 版本
        let schema: any VersionedSchema.Type

        /// 該版本在 `BuyLedgerMigrationPlan.schemas` 中的位置
        let planIndex: Int

        /// 使用頂層型別的實體名稱，沒列出的實體使用該版本的凍結型別
        let topLevelEntityNames: Set<String>
    }

    /// 遷移測試寫入凍結版本訂單的欄位，未指定的欄位使用各測試共用的固定值
    struct ShadowOrderFields: Sendable {

        /// 訂單識別碼
        let id: String

        /// 訂單日期
        var date = Date(timeIntervalSince1970: 1_700_000_000)

        /// 訂單來源名稱
        var orderSource = "蝦皮"

        /// 付款方式名稱
        var paymentMethod = "orders.list.label.cashDelivery"

        /// 刷卡手續費率
        var cardFeeRate: Decimal = 0

        /// 平台手續費率
        var platformFeeRate: Decimal = 0

        /// 金流手續費率
        var paymentFeeRate: Decimal = 0

        /// 對帳狀態
        var reconciliationStatus = "對帳成功"

        /// 訂單照片
        var photos: [Data] = []
    }

    /// 遷移測試寫入凍結版本的付款方式主檔列
    struct ShadowPaymentMethod: Sendable {

        /// 付款方式名稱
        let name: String

        /// 是否屬於無卡類付款方式
        var isCardless = false

        /// 是否屬於銀行匯款類付款方式
        var isBankTransfer = false

        /// 是否屬於貨到付款類付款方式
        var isCashOnDelivery = false
    }

    /// 遷移測試寫入凍結版本的訂單來源與付款方式主檔列
    struct ShadowLookupRows: Sendable {

        /// 訂單來源名稱
        var orderSourceNames: [String] = []

        /// 付款方式主檔列
        var paymentMethods: [ShadowPaymentMethod] = []
    }

    /// 遷移後讀出的費用項目欄位，以費用項目名稱為鍵比對
    struct MigratedFeeItem: Equatable, Sendable {

        /// 計算方式的原始字串
        let calculation: String

        /// 比例基準的原始字串
        let rateBase: String

        /// 尾數處理的原始字串
        let rounding: String

        /// 預設值
        let defaultValue: Decimal

        /// 是否自動帶入新訂單
        let appliesToNewOrders: Bool
    }

    /// 遷移後讀出的訂單來源設定，以訂單來源名稱為鍵比對
    struct MigratedOrderSource: Equatable, Sendable {

        /// 訂單來源的費用項目值
        let fees: [PersistedFeeItemValue]

        /// 訂單來源接受的付款方式與各自的費用
        let acceptedPaymentMethods: [PersistedAcceptedPaymentMethod]
    }

    /// V19 遷移後讀出的訂單欄位，以訂單識別碼為鍵比對
    struct MigratedOrder: Equatable, Sendable {

        /// 訂單來源名稱
        let orderSource: String

        /// 付款方式名稱
        let paymentMethod: String

        /// 費用清單
        let feeEntries: [PersistedFeeEntry]
    }

    /// V18 遷移後讀出的訂單欄位，含 V19 才移除的舊欄位，以訂單識別碼為鍵比對
    struct MigratedV18Order: Equatable, Sendable {

        /// 訂單來源名稱
        let orderSource: String

        /// 付款方式名稱
        let paymentMethod: String

        /// 是否以貨到付款方式成立
        let isCashOnDelivery: Bool

        /// 刷卡手續費率
        let cardFeeRate: Decimal

        /// 平台手續費率
        let platformFeeRate: Decimal

        /// 金流手續費率
        let paymentFeeRate: Decimal

        /// 費用清單
        let feeEntries: [PersistedFeeEntry]
    }

    /// 遷移後讀出的訂單內容欄位，以訂單識別碼為鍵比對，確認費用以外的欄位沒有被回填改動
    struct MigratedOrderContent: Equatable, Sendable {

        /// 客戶資料
        let customer: LedgerCustomer

        /// 商品類別清單
        let categories: [String]

        /// 歸屬的開團名稱清單
        let campaignNames: [String]

        /// 合併來源訂單編號
        let mergedSourceIDs: [String]

        /// 對帳狀態
        let reconciliationStatus: String

        /// 訂單照片
        let photos: [Data]
    }

    /// 遷移後從 V19 store 讀出的訂單、訂單內容、費用項目、訂單來源設定與付款方式旗標
    struct MigratedStore: Sendable {

        /// 以訂單識別碼為鍵的訂單
        let orders: [String: MigratedOrder]

        /// 以訂單識別碼為鍵的訂單內容欄位
        let orderContents: [String: MigratedOrderContent]

        /// 以費用項目名稱為鍵的費用項目
        let feeItems: [String: MigratedFeeItem]

        /// 以訂單來源名稱為鍵的訂單來源設定
        let orderSources: [String: MigratedOrderSource]

        /// 以付款方式名稱為鍵的付款方式旗標
        let paymentMethods: [String: PaymentMethodFlags]
    }

    /// 遷移後從 V18 store 讀出的訂單、費用項目、訂單來源設定與付款方式旗標，訂單含舊欄位
    struct MigratedV18Store: Sendable {

        /// 以訂單識別碼為鍵的訂單
        let orders: [String: MigratedV18Order]

        /// 以費用項目名稱為鍵的費用項目
        let feeItems: [String: MigratedFeeItem]

        /// 以訂單來源名稱為鍵的訂單來源設定
        let orderSources: [String: MigratedOrderSource]

        /// 以付款方式名稱為鍵的付款方式旗標
        let paymentMethods: [String: PaymentMethodFlags]
    }

    /// 只到 V16 的遷移計畫，取 `BuyLedgerMigrationPlan` 的前兩個版本與第一個階段
    ///
    /// - Note: 完整計畫末端有 V17 → V18 與 V18 → V19 的 custom 階段，
    ///   以完整計畫把舊 store 遷移到中間版本會丟出 `loadIssueModelContainer`
    enum MigrationPlanThroughV16: SchemaMigrationPlan {

        /// 遷移計畫的版本，V15 與 V16
        static var schemas: [any VersionedSchema.Type] {
            Array(BuyLedgerMigrationPlan.schemas.prefix(2))
        }

        /// 遷移計畫的階段，V15 → V16
        static var stages: [MigrationStage] {
            Array(BuyLedgerMigrationPlan.stages.prefix(1))
        }
    }

    /// 只到 V17 的遷移計畫，取 `BuyLedgerMigrationPlan` 的前三個版本與前兩個階段
    ///
    /// - Note: 完整計畫末端有 V17 → V18 與 V18 → V19 的 custom 階段，
    ///   以完整計畫把舊 store 遷移到中間版本會丟出 `loadIssueModelContainer`
    enum MigrationPlanThroughV17: SchemaMigrationPlan {

        /// 遷移計畫的版本，V15、V16 與 V17
        static var schemas: [any VersionedSchema.Type] {
            Array(BuyLedgerMigrationPlan.schemas.prefix(3))
        }

        /// 遷移計畫的階段，V15 → V16 與 V16 → V17
        static var stages: [MigrationStage] {
            Array(BuyLedgerMigrationPlan.stages.prefix(2))
        }
    }

    /// 只到 V18 的遷移計畫，取 `BuyLedgerMigrationPlan` 的前四個版本與前三個階段
    ///
    /// - Note: 完整計畫末端有 V18 → V19 的 custom 階段，
    ///   以完整計畫把舊 store 遷移到 V18 會丟出 `loadIssueModelContainer`
    enum MigrationPlanThroughV18: SchemaMigrationPlan {

        /// 遷移計畫的版本，V15 至 V18
        static var schemas: [any VersionedSchema.Type] {
            Array(BuyLedgerMigrationPlan.schemas.prefix(4))
        }

        /// 遷移計畫的階段，V15 → V16、V16 → V17 與 V17 → V18
        static var stages: [MigrationStage] {
            Array(BuyLedgerMigrationPlan.stages.prefix(3))
        }
    }

    /// 只到 V18 且 V17 → V18 階段沒有回填的遷移計畫，用來產生回填中斷後留下的 V18 store
    ///
    /// - Note: V17 → V18 與正式計畫同為 custom 階段，只少了 `didMigrate` 的回填
    enum MigrationPlanV18WithoutBackfill: SchemaMigrationPlan {

        /// 遷移計畫的版本，V15 至 V18
        static var schemas: [any VersionedSchema.Type] {
            Array(BuyLedgerMigrationPlan.schemas.prefix(4))
        }

        /// 遷移計畫的階段，V15 → V16、V16 → V17 與沒有回填的 V17 → V18
        static var stages: [MigrationStage] {
            let stageWithoutBackfill = MigrationStage.custom(
                fromVersion: BuyLedgerSchemaV17.self,
                toVersion: BuyLedgerSchemaV18.self,
                willMigrate: nil,
                didMigrate: nil
            )
            return Array(BuyLedgerMigrationPlan.stages.prefix(2)) + [stageWithoutBackfill]
        }
    }

    /// 代表尚未建立單欄索引的測試 schema
    ///
    /// - Note: `@Model` 巨集展開在檔案層級，巢狀型別不能是 `private`
    enum IndexAdditionNoIndexSchema: VersionedSchema {

        /// 保存探針欄位的測試模型，用來驗證新增索引時既有資料仍可讀取
        ///
        /// - Note: 須與 `IndexAdditionIndexedSchema.ProbeRecord` 使用相同類別名稱，讓 SwiftData 將兩者視為同一張表
        @Model
        final class ProbeRecord {

            /// 寫入的探針識別值，重開後用來確認讀回的是同一筆
            var identifier: String

            /// 用於確認原始資料保留的文字
            var label: String

            /// 建立探針記錄
            ///
            /// - Parameters:
            ///   - identifier: 記錄識別值
            ///   - label: 要寫入的文字，用來確認原始資料保留
            init(identifier: String, label: String) {
                self.identifier = identifier
                self.label = label
            }
        }

        /// 版本號與加索引版相同，模擬不拉新版本
        static var versionIdentifier: Schema.Version {
            Schema.Version(1, 0, 0)
        }

        /// 此 schema 唯一包含的持久化模型
        static var models: [any PersistentModel.Type] {
            [ProbeRecord.self]
        }
    }

    /// 代表加入單欄索引後的同版本測試 schema
    ///
    /// - Note: `@Model` 巨集展開在檔案層級，巢狀型別不能是 `private`
    enum IndexAdditionIndexedSchema: VersionedSchema {

        /// 加上單欄索引的測試模型，用來驗證同版本 schema 可直接開啟
        ///
        /// - Note: 須與 `IndexAdditionNoIndexSchema.ProbeRecord` 使用相同類別名稱，讓 SwiftData 將兩者視為同一張表
        @Model
        final class ProbeRecord {

            /// 此欄位 `identifier` 的單欄索引
            #Index<ProbeRecord>([\.identifier])

            /// 建立單欄索引的欄位，重開後用來確認讀回的是同一筆
            var identifier: String

            /// 用於確認原始資料保留的文字
            var label: String

            /// 建立探針記錄
            ///
            /// - Parameters:
            ///   - identifier: 記錄識別值
            ///   - label: 要寫入的文字，用來確認原始資料保留
            init(identifier: String, label: String) {
                self.identifier = identifier
                self.label = label
            }
        }

        /// 版本號與無索引版相同，模擬不拉新版本
        static var versionIdentifier: Schema.Version {
            Schema.Version(1, 0, 0)
        }

        /// 此 schema 唯一包含的持久化模型
        static var models: [any PersistentModel.Type] {
            [ProbeRecord.self]
        }
    }
}

// MARK: - Private Method

private extension SchemaMigrationTests {

    /// 建立每個測試獨立的磁碟 store URL
    ///
    /// - Returns: 暫存 store 路徑
    /// - Throws: 暫存目錄建立失敗時丟出檔案系統錯誤
    func makeTemporaryStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "BuyLedgerMigrationTests", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: "\(UUID().uuidString).store", directoryHint: .notDirectory)
    }

    /// 移除 store 主檔與相關附屬檔案
    ///
    /// - Parameter url: 要移除的 store URL
    func removeStore(at url: URL) {
        let fileManager = FileManager.default
        for suffix in ["", "-wal", "-shm"] {
            let candidate = URL(filePath: url.path + suffix)
            do {
                try fileManager.removeItem(at: candidate)
            } catch {
                guard fileManager.fileExists(atPath: candidate.path) else {
                    continue
                }
                Issue.record("無法清除測試 store：\(error.localizedDescription)")
            }
        }
    }

    /// 建立含訂單、照片、對帳主檔與其他主檔資料列的 V15 測試 store
    ///
    /// - Parameters:
    ///   - url: 要建立的 store URL
    ///   - photo: 每筆訂單要寫入的照片資料
    ///   - reconciliationStatuses: 每筆訂單的對帳狀態，筆數也是訂單筆數
    ///   - masterNames: V15 對帳狀態主檔的全部名稱
    ///   - lookups: 要另外寫入的訂單來源與付款方式主檔列，預設沒有
    /// - Throws: SwiftData 容器建立或初始資料寫入失敗時丟出錯誤
    func seedV15Store(
        at url: URL,
        photo: Data,
        reconciliationStatuses: [String],
        masterNames: [String],
        lookups: ShadowLookupRows = ShadowLookupRows()
    ) throws {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV15.self,
            migrationPlan: nil,
            url: url
        )
        let context = ModelContext(container)

        for (index, status) in reconciliationStatuses.enumerated() {
            let fields = ShadowOrderFields(
                id: String(format: "BL-V15-%03d", index),
                reconciliationStatus: status,
                photos: [photo]
            )
            context.insert(makeV15Order(fields))
        }
        for name in masterNames {
            context.insert(BuyLedgerSchemaV15.VerificationStatusRecord(name: name))
        }
        for name in lookups.orderSourceNames {
            context.insert(BuyLedgerSchemaV15.OrderSourceRecord(name: name))
        }
        for method in lookups.paymentMethods {
            context.insert(
                BuyLedgerSchemaV15.PaymentMethodRecord(
                    name: method.name,
                    isCardless: method.isCardless,
                    isBankTransfer: method.isBankTransfer,
                    isCashOnDelivery: method.isCashOnDelivery
                )
            )
        }
        try context.save()
    }

    /// 以指定 schema 開啟暫存 store
    ///
    /// - Parameters:
    ///   - versionedSchema: 要開啟的版本化 schema
    ///   - migrationPlan: 開啟 store 時使用的遷移計畫，無遷移時傳入 `nil`
    ///   - url: store 的檔案 URL
    /// - Returns: 已開啟的 SwiftData 容器
    /// - Throws: SwiftData 容器建立失敗時丟出錯誤
    func makeContainer(
        versionedSchema: any VersionedSchema.Type,
        migrationPlan: (any SchemaMigrationPlan.Type)?,
        url: URL
    ) throws -> ModelContainer {
        let schema = Schema(versionedSchema: versionedSchema)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)

        return try TestContainerCreationLock.withLock {
            try ModelContainer(
                for: schema,
                migrationPlan: migrationPlan,
                configurations: configuration
            )
        }
    }

    /// 以固定的客戶、商品與運費欄位建立 V15 的凍結訂單
    ///
    /// - Parameter fields: 訂單識別碼、日期、名稱、費率、對帳狀態與照片
    /// - Returns: V15 的凍結訂單記錄
    func makeV15Order(_ fields: ShadowOrderFields) -> BuyLedgerSchemaV15.OrderRecord {
        BuyLedgerSchemaV15.OrderRecord(
            id: fields.id,
            customer: LedgerCustomer(name: "測試客戶", initials: "VX", tier: .regular),
            status: .confirmed,
            currency: "TWD",
            date: fields.date,
            items: [],
            itemCost: 0,
            domesticShipping: 100,
            internationalShipping: 200,
            foreignDomesticShipping: 0,
            cardFeeRate: fields.cardFeeRate,
            platformFeeRate: fields.platformFeeRate,
            paymentFeeRate: fields.paymentFeeRate,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: fields.orderSource,
            categories: ["美妝", "服飾"],
            paymentMethod: fields.paymentMethod,
            notes: "",
            verificationStatus: fields.reconciliationStatus,
            campaignNames: ["春團", "夏團"],
            paymentReceiptStatus: "pending",
            isCashOnDelivery: true,
            photos: fields.photos,
            mergedSourceIDs: ["BL-SRC-001", "BL-SRC-002"]
        )
    }

    /// 開啟 V16 schema 並讀取訂單
    ///
    /// - Parameters:
    ///   - url: store 的檔案 URL
    ///   - migrationPlan: 開啟 store 時使用的遷移計畫
    /// - Returns: V16 schema 的訂單記錄
    /// - Throws: SwiftData 容器建立或訂單讀取失敗時丟出錯誤
    func fetchV16Orders(
        at url: URL,
        migrationPlan: any SchemaMigrationPlan.Type
    ) throws -> [BuyLedgerSchemaV16.OrderRecord] {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV16.self,
            migrationPlan: migrationPlan,
            url: url
        )
        let context = ModelContext(container)

        return try context.fetch(FetchDescriptor<BuyLedgerSchemaV16.OrderRecord>())
    }

    /// 開啟指定 schema 並讀取對帳狀態主檔
    ///
    /// - Parameters:
    ///   - url: store 的檔案 URL
    ///   - versionedSchema: 要開啟的版本化 schema
    ///   - migrationPlan: 開啟 store 時使用的遷移計畫
    /// - Returns: 對帳狀態名稱
    /// - Throws: SwiftData 容器建立或主檔讀取失敗時丟出錯誤
    func fetchReconciliationStatuses(
        at url: URL,
        versionedSchema: any VersionedSchema.Type,
        migrationPlan: any SchemaMigrationPlan.Type
    ) throws -> [String] {
        let container = try makeContainer(
            versionedSchema: versionedSchema,
            migrationPlan: migrationPlan,
            url: url
        )
        let context = ModelContext(container)

        return try context.fetch(FetchDescriptor<ReconciliationStatusRecord>()).map {
            $0.name
        }
    }

    /// 以固定的客戶、商品與運費欄位建立 V16 的凍結訂單
    ///
    /// - Parameter fields: 訂單識別碼、日期、名稱、費率、對帳狀態與照片
    /// - Returns: V16 的凍結訂單記錄
    func makeV16Order(_ fields: ShadowOrderFields) -> BuyLedgerSchemaV16.OrderRecord {
        BuyLedgerSchemaV16.OrderRecord(
            id: fields.id,
            customer: LedgerCustomer(name: "測試客戶", initials: "VX", tier: .regular),
            status: .confirmed,
            currency: "TWD",
            date: fields.date,
            items: [],
            itemCost: 0,
            domesticShipping: 100,
            internationalShipping: 200,
            foreignDomesticShipping: 0,
            cardFeeRate: fields.cardFeeRate,
            platformFeeRate: fields.platformFeeRate,
            paymentFeeRate: fields.paymentFeeRate,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: fields.orderSource,
            categories: ["美妝", "服飾"],
            paymentMethod: fields.paymentMethod,
            notes: "",
            reconciliationStatus: fields.reconciliationStatus,
            campaignNames: ["春團", "夏團"],
            paymentReceiptStatus: "pending",
            isCashOnDelivery: true,
            photos: fields.photos,
            mergedSourceIDs: ["BL-SRC-001", "BL-SRC-002"]
        )
    }

    /// 建立遷移測試固定欄位的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - photos: 訂單照片
    ///   - reconciliationStatus: 訂單的對帳狀態
    /// - Returns: 遷移測試使用的領域訂單
    func makeOrder(id: String, photos: [Data], reconciliationStatus: String) -> LedgerOrder {
        LedgerOrder(
            id: id,
            customer: LedgerCustomer(name: "測試客戶", initials: "VX", tier: .regular),
            status: .confirmed,
            currency: .twd,
            date: Date(timeIntervalSince1970: 1_700_000_000),
            items: [],
            itemCost: 0,
            domesticShipping: 100,
            internationalShipping: 200,
            foreignDomesticShipping: 0,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "蝦皮",
            categories: ["美妝", "服飾"],
            paymentMethod: "orders.list.label.cashDelivery",
            notes: "",
            reconciliationStatus: reconciliationStatus,
            campaignNames: ["春團", "夏團"],
            paymentReceiptStatus: .pending,
            photos: photos,
            mergedSourceIDs: ["BL-SRC-001", "BL-SRC-002"],
            feeEntries: []
        )
    }

    /// 建立含照片與對帳主檔的 V16 測試 store
    ///
    /// - Parameters:
    ///   - url: 要建立的 store URL
    ///   - orderPhotos: 訂單識別值對應的照片清單
    ///   - masterNames: 對帳狀態主檔的全部名稱
    /// - Throws: SwiftData 容器建立或初始資料寫入失敗時丟出錯誤
    func seedV16Store(at url: URL, orderPhotos: [String: [Data]], masterNames: [String]) throws {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV16.self,
            migrationPlan: nil,
            url: url
        )
        let context = ModelContext(container)

        let sortedOrderPhotos = orderPhotos.sorted { lhs, rhs in
            lhs.key < rhs.key
        }
        for (id, photos) in sortedOrderPhotos {
            context.insert(makeV16Order(ShadowOrderFields(id: id, photos: photos)))
        }
        for name in masterNames {
            context.insert(ReconciliationStatusRecord(name: name))
        }
        try context.save()
    }

    /// 開啟 V17 schema 並讀取訂單
    ///
    /// - Parameters:
    ///   - url: store 的檔案 URL
    ///   - migrationPlan: 開啟 store 時使用的遷移計畫
    /// - Returns: V17 的凍結訂單記錄
    /// - Throws: SwiftData 容器建立或訂單讀取失敗時丟出錯誤
    func fetchV17Orders(
        at url: URL,
        migrationPlan: any SchemaMigrationPlan.Type
    ) throws -> [BuyLedgerSchemaV17.OrderRecord] {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV17.self,
            migrationPlan: migrationPlan,
            url: url
        )
        let context = ModelContext(container)

        return try context.fetch(FetchDescriptor<BuyLedgerSchemaV17.OrderRecord>())
    }

    /// 建立含訂單、訂單來源與付款方式主檔列的 V17 測試 store
    ///
    /// - Parameters:
    ///   - url: 要建立的 store URL
    ///   - orders: 要寫入的凍結訂單欄位
    ///   - lookups: 要寫入的訂單來源與付款方式主檔列
    /// - Throws: SwiftData 容器建立或初始資料寫入失敗時丟出錯誤
    func seedV17Store(at url: URL, orders: [ShadowOrderFields], lookups: ShadowLookupRows) throws {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV17.self,
            migrationPlan: nil,
            url: url
        )
        let context = ModelContext(container)

        for fields in orders {
            context.insert(makeV17Order(fields))
        }
        for name in lookups.orderSourceNames {
            context.insert(BuyLedgerSchemaV17.OrderSourceRecord(name: name))
        }
        for method in lookups.paymentMethods {
            context.insert(
                BuyLedgerSchemaV17.PaymentMethodRecord(
                    name: method.name,
                    isCardless: method.isCardless,
                    isBankTransfer: method.isBankTransfer,
                    isCashOnDelivery: method.isCashOnDelivery
                )
            )
        }
        try context.save()
    }

    /// 以固定的客戶、商品與運費欄位建立 V17 的凍結訂單
    ///
    /// - Parameter fields: 訂單識別碼、日期、名稱、費率、對帳狀態與照片
    /// - Returns: V17 的凍結訂單記錄
    func makeV17Order(_ fields: ShadowOrderFields) -> BuyLedgerSchemaV17.OrderRecord {
        BuyLedgerSchemaV17.OrderRecord(
            id: fields.id,
            customer: LedgerCustomer(name: "測試客戶", initials: "VX", tier: .regular),
            status: .confirmed,
            currency: "TWD",
            date: fields.date,
            items: [],
            itemCost: 0,
            domesticShipping: 100,
            internationalShipping: 200,
            foreignDomesticShipping: 0,
            cardFeeRate: fields.cardFeeRate,
            platformFeeRate: fields.platformFeeRate,
            paymentFeeRate: fields.paymentFeeRate,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: fields.orderSource,
            categories: ["美妝", "服飾"],
            paymentMethod: fields.paymentMethod,
            notes: "",
            reconciliationStatus: fields.reconciliationStatus,
            campaignNames: ["春團", "夏團"],
            paymentReceiptStatus: "pending",
            isCashOnDelivery: true,
            photos: fields.photos,
            mergedSourceIDs: ["BL-SRC-001", "BL-SRC-002"]
        )
    }

    /// 建立含訂單、訂單來源、付款方式與費用項目主檔列的 V18 測試 store
    ///
    /// - Parameters:
    ///   - url: 要建立的 store URL
    ///   - orders: 要寫入的凍結訂單欄位，費用清單都是空的
    ///   - lookups: 要寫入的訂單來源與付款方式主檔列
    ///   - feeItems: 要寫入的費用項目
    /// - Throws: SwiftData 容器建立或初始資料寫入失敗時丟出錯誤
    func seedV18Store(
        at url: URL,
        orders: [ShadowOrderFields],
        lookups: ShadowLookupRows,
        feeItems: [FeeBackfillRecordsTestSupport.FeeItemContent]
    ) throws {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV18.self,
            migrationPlan: nil,
            url: url
        )
        let context = ModelContext(container)

        for fields in orders {
            context.insert(makeV18Order(fields))
        }
        for name in lookups.orderSourceNames {
            context.insert(OrderSourceRecord(name: name))
        }
        for method in lookups.paymentMethods {
            context.insert(
                BuyLedgerSchemaV18.PaymentMethodRecord(
                    name: method.name,
                    isCardless: method.isCardless,
                    isBankTransfer: method.isBankTransfer,
                    isCashOnDelivery: method.isCashOnDelivery
                )
            )
        }
        for feeItem in feeItems {
            context.insert(
                FeeItemRecord(
                    name: feeItem.name,
                    calculation: feeItem.calculation,
                    rateBase: feeItem.rateBase,
                    rounding: feeItem.rounding,
                    defaultValue: feeItem.defaultValue,
                    appliesToNewOrders: feeItem.appliesToNewOrders
                )
            )
        }
        try context.save()
    }

    /// 以固定的客戶、商品與運費欄位建立沒有費用清單的 V18 凍結訂單
    ///
    /// - Parameter fields: 訂單識別碼、日期、名稱、費率、對帳狀態與照片
    /// - Returns: V18 的凍結訂單記錄
    func makeV18Order(_ fields: ShadowOrderFields) -> BuyLedgerSchemaV18.OrderRecord {
        BuyLedgerSchemaV18.OrderRecord(
            id: fields.id,
            customer: LedgerCustomer(name: "測試客戶", initials: "VX", tier: .regular),
            status: .confirmed,
            currency: "TWD",
            date: fields.date,
            items: [],
            itemCost: 0,
            domesticShipping: 100,
            internationalShipping: 200,
            foreignDomesticShipping: 0,
            cardFeeRate: fields.cardFeeRate,
            platformFeeRate: fields.platformFeeRate,
            paymentFeeRate: fields.paymentFeeRate,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: fields.orderSource,
            categories: ["美妝", "服飾"],
            paymentMethod: fields.paymentMethod,
            notes: "",
            reconciliationStatus: fields.reconciliationStatus,
            campaignNames: ["春團", "夏團"],
            paymentReceiptStatus: "pending",
            isCashOnDelivery: true,
            photos: fields.photos,
            mergedSourceIDs: ["BL-SRC-001", "BL-SRC-002"],
            feeEntries: []
        )
    }

    /// 以遷移計畫開啟 V18 store，讀出訂單與舊欄位、費用項目、訂單來源設定與付款方式旗標
    ///
    /// - Parameters:
    ///   - url: store 的檔案 URL
    ///   - migrationPlan: 開啟 store 時使用的遷移計畫，目標版本是 V18
    /// - Returns: 遷移後的資料，以名稱或識別碼為鍵；鍵重複時記錄測試問題
    /// - Throws: SwiftData 容器建立、遷移或資料讀取失敗時丟出錯誤
    func fetchMigratedV18Store(
        at url: URL,
        migrationPlan: any SchemaMigrationPlan.Type
    ) throws -> MigratedV18Store {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV18.self,
            migrationPlan: migrationPlan,
            url: url
        )
        let context = ModelContext(container)

        let orderRecords = try context.fetch(FetchDescriptor<BuyLedgerSchemaV18.OrderRecord>())
        let orders = orderRecords.map {
            (
                $0.id,
                MigratedV18Order(
                    orderSource: $0.orderSource,
                    paymentMethod: $0.paymentMethod,
                    isCashOnDelivery: $0.isCashOnDelivery,
                    cardFeeRate: $0.cardFeeRate,
                    platformFeeRate: $0.platformFeeRate,
                    paymentFeeRate: $0.paymentFeeRate,
                    feeEntries: $0.feeEntries
                )
            )
        }
        let paymentMethodRecords = try context.fetch(
            FetchDescriptor<BuyLedgerSchemaV18.PaymentMethodRecord>()
        )
        let paymentMethods = paymentMethodRecords.map {
            (
                $0.name,
                PaymentMethodFlags(isCardless: $0.isCardless, isBankTransfer: $0.isBankTransfer)
            )
        }
        let feeItems = try readMigratedFeeItems(from: context)
        let orderSources = try readMigratedOrderSources(from: context)
        return MigratedV18Store(
            orders: uniquelyKeyed(orders, entity: "訂單"),
            feeItems: feeItems,
            orderSources: orderSources,
            paymentMethods: uniquelyKeyed(paymentMethods, entity: "付款方式")
        )
    }

    /// 以完整遷移計畫開啟 V19 store，讀出訂單、費用項目、訂單來源設定與付款方式旗標
    ///
    /// - Parameter url: store 的檔案 URL
    /// - Returns: 遷移後的資料，以名稱或識別碼為鍵；鍵重複時記錄測試問題
    /// - Throws: SwiftData 容器建立、遷移或資料讀取失敗時丟出錯誤
    func fetchMigratedStore(at url: URL) throws -> MigratedStore {
        let container = try makeContainer(
            versionedSchema: BuyLedgerSchemaV19.self,
            migrationPlan: BuyLedgerMigrationPlan.self,
            url: url
        )
        let context = ModelContext(container)

        let orderRecords = try context.fetch(FetchDescriptor<OrderRecord>())
        let orders = orderRecords.map {
            (
                $0.id,
                MigratedOrder(
                    orderSource: $0.orderSource,
                    paymentMethod: $0.paymentMethod,
                    feeEntries: $0.feeEntries
                )
            )
        }
        let orderContents = orderRecords.map {
            (
                $0.id,
                MigratedOrderContent(
                    customer: $0.customer,
                    categories: $0.categories,
                    campaignNames: $0.campaignNames,
                    mergedSourceIDs: $0.mergedSourceIDs,
                    reconciliationStatus: $0.reconciliationStatus,
                    photos: $0.photos
                )
            )
        }
        let paymentMethodRecords = try context.fetch(FetchDescriptor<PaymentMethodRecord>())
        let paymentMethods = paymentMethodRecords.map {
            ($0.name, $0.flags)
        }
        let feeItems = try readMigratedFeeItems(from: context)
        let orderSources = try readMigratedOrderSources(from: context)
        return MigratedStore(
            orders: uniquelyKeyed(orders, entity: "訂單"),
            orderContents: uniquelyKeyed(orderContents, entity: "訂單"),
            feeItems: feeItems,
            orderSources: orderSources,
            paymentMethods: uniquelyKeyed(paymentMethods, entity: "付款方式")
        )
    }

    /// 讀出費用項目，V18 與 V19 都引用頂層的費用項目型別
    ///
    /// - Parameter context: 讀取使用的資料庫 `context`
    /// - Returns: 以費用項目名稱為鍵的費用項目；鍵重複時記錄測試問題
    /// - Throws: 資料讀取失敗時丟出錯誤
    func readMigratedFeeItems(from context: ModelContext) throws -> [String: MigratedFeeItem] {
        let feeItems = try context.fetch(FetchDescriptor<FeeItemRecord>()).map {
            (
                $0.name,
                MigratedFeeItem(
                    calculation: $0.calculation,
                    rateBase: $0.rateBase,
                    rounding: $0.rounding,
                    defaultValue: $0.defaultValue,
                    appliesToNewOrders: $0.appliesToNewOrders
                )
            )
        }
        return uniquelyKeyed(feeItems, entity: "費用項目")
    }

    /// 讀出訂單來源設定，V18 與 V19 都引用頂層的訂單來源型別
    ///
    /// - Parameter context: 讀取使用的資料庫 `context`
    /// - Returns: 以訂單來源名稱為鍵的設定；鍵重複時記錄測試問題
    /// - Throws: 資料讀取失敗時丟出錯誤
    func readMigratedOrderSources(
        from context: ModelContext
    ) throws -> [String: MigratedOrderSource] {
        let orderSources = try context.fetch(FetchDescriptor<OrderSourceRecord>()).map {
            (
                $0.name,
                MigratedOrderSource(
                    fees: $0.fees,
                    acceptedPaymentMethods: $0.acceptedPaymentMethods
                )
            )
        }
        return uniquelyKeyed(orderSources, entity: "訂單來源")
    }

    /// 建立回填成功後的三個費用項目預期欄位
    ///
    /// - Parameter cardDefaultValue: 刷卡手續費預期的預設值
    /// - Returns: 以名稱為鍵的刷卡、平台、金流三個費用項目
    func backfilledFeeItems(cardDefaultValue: Decimal) -> [String: MigratedFeeItem] {
        [
            "刷卡手續費": MigratedFeeItem(
                calculation: "rate",
                rateBase: "foreignCardPayment",
                rounding: "unrounded",
                defaultValue: cardDefaultValue,
                appliesToNewOrders: true
            ),
            "平台手續費": MigratedFeeItem(
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "roundUp",
                defaultValue: 0,
                appliesToNewOrders: false
            ),
            "金流手續費": MigratedFeeItem(
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: 0,
                appliesToNewOrders: false
            ),
        ]
    }

    /// 把成對的鍵與值轉成字典，鍵重複時記錄測試問題，避免合併重複記錄後讓筆數斷言失效
    ///
    /// - Parameters:
    ///   - pairs: 鍵與值的配對
    ///   - entity: 重複時顯示在測試問題中的記錄種類
    /// - Returns: 以鍵對應值的字典，重複的鍵保留先出現的值
    func uniquelyKeyed<Value>(_ pairs: [(String, Value)], entity: String) -> [String: Value] {
        let dictionary = Dictionary(pairs) { first, _ in first }
        #expect(dictionary.count == pairs.count, "遷移後的\(entity)記錄出現重複的鍵")
        return dictionary
    }
}
