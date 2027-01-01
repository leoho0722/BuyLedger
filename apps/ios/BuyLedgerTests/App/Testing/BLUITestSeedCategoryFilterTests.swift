//
//  BLUITestSeedCategoryFilterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

#if DEBUG

/// `BLUITestSeedCategoryFilter` 與大量分類情境的單元測試，涵蓋寫入後讀回的開團、訂單、類別與付款方式
struct BLUITestSeedCategoryFilterTests {

    // MARK: - Properties

    /// 測試共用的固定時間與曆法
    private let environment = TestEnvironment()

    /// 驗證分類篩選情境寫入後，讀回 3 個開團與 10 筆訂單
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_分類篩選情境_讀回三個開團與十筆訂單() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilter)

        // When
        let campaignCount = seeded.campaigns.count
        let orderCount = seeded.orders.count

        // Then
        #expect(campaignCount == 3)
        #expect(orderCount == 10)
    }

    /// 驗證分類篩選情境讀回後，開團中的類別為美妝、3C 與零食，其餘五個類別歸為已收單
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_分類篩選情境_讀回開團中與已收單類別符合規格() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilter)

        // When
        let ongoing = seeded.ongoingCategories
        let closed = seeded.closedCategories

        // Then
        #expect(ongoing == ["美妝", "3C", "零食"])
        #expect(closed == ["服飾", "精品", "生活雜貨", "書籍", "aespa Lemonade QQ 音樂限定禮包"])
    }

    /// 驗證長名稱類別不屬於開團中的訂單，只歸為已收單
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_分類篩選情境_讀回長名稱類別只歸入已收單() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilter)

        // When
        let ongoing = seeded.ongoingCategories
        let closed = seeded.closedCategories

        // Then
        #expect(!ongoing.isEmpty)
        #expect(!ongoing.contains("aespa Lemonade QQ 音樂限定禮包"))
        #expect(closed.contains("aespa Lemonade QQ 音樂限定禮包"))
    }

    /// 驗證分類篩選情境的付款方式主檔至少兩種，且包含信用卡與銀行轉帳
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_分類篩選情境_付款方式至少兩種() throws {
        // Given
        let container = TestContainerCreationLock().withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(.categoryFilter, referenceDate: environment.fixedNow)
        try seedContext.save()

        // Then
        let names = try ModelContext(container)
            .fetch(FetchDescriptor<PaymentMethodRecord>())
            .map(\.name)
        #expect(names.count >= 2)
        #expect(names.contains("信用卡"))
        #expect(names.contains("銀行轉帳"))
    }

    /// 驗證讀回的訂單裡，日期在本月、以信用卡付款而且類別是美妝或書籍的只有四筆，由新到舊為 001、004、007、010
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_本月信用卡的美妝與書籍_只有四筆訂單符合() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilter)
        let calendar = environment.fixedCalendar()

        // When
        let matchingOrders = seeded.orders.filter { order in
            calendar.isDate(order.date, equalTo: environment.fixedNow, toGranularity: .month)
                && order.paymentMethod == "信用卡"
                && !Set(order.categories).isDisjoint(with: ["美妝", "書籍"])
        }

        // Then
        #expect(
            matchingOrders.sorted { $0.date > $1.date }.map(\.id) == [
                "UITEST-CF-001",
                "UITEST-CF-004",
                "UITEST-CF-007",
                "UITEST-CF-010",
            ]
        )
    }

    /// 驗證讀回的十筆訂單編號連續，而且都是已確認的訂單，不套用篩選條件時不會有訂單因為狀態而少掉
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_分類篩選情境_十筆訂單都已確認() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilter)

        // When
        let confirmedOrders = seeded.orders.filter { $0.status == .confirmed }

        // Then
        #expect(
            confirmedOrders.map(\.id) == [
                "UITEST-CF-001",
                "UITEST-CF-002",
                "UITEST-CF-003",
                "UITEST-CF-004",
                "UITEST-CF-005",
                "UITEST-CF-006",
                "UITEST-CF-007",
                "UITEST-CF-008",
                "UITEST-CF-009",
                "UITEST-CF-010",
            ]
        )
    }

    /// 驗證分類篩選大量情境寫入後，類別與付款方式的數量分別為 300 與 30
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_大量分類情境_類別與付款方式數量符合規格() throws {
        // Given
        let container = TestContainerCreationLock().withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(.categoryFilterLarge, referenceDate: environment.fixedNow)
        try seedContext.save()

        // Then
        let context = ModelContext(container)
        let categoryCount = try context.fetchCount(FetchDescriptor<CategoryRecord>())
        let paymentMethodCount = try context.fetchCount(FetchDescriptor<PaymentMethodRecord>())
        #expect(categoryCount == 300)
        #expect(paymentMethodCount == 30)
    }

    /// 驗證分類篩選大量情境讀回後，只有 1 個開團與 300 筆訂單
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_大量分類情境_讀回一個開團與三百筆訂單() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilterLarge)

        // When
        let campaignCount = seeded.campaigns.count
        let orderCount = seeded.orders.count

        // Then
        #expect(campaignCount == 1)
        #expect(orderCount == 300)
    }

    /// 驗證分類篩選大量情境讀回後，開團中只有前五個類別，其餘 295 個歸為已收單
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_大量分類情境_開團中類別為前五個() throws {
        // Given
        let seeded = try seedAndReadBack(.categoryFilterLarge)

        // When
        let ongoing = seeded.ongoingCategories
        let closedCount = seeded.closedCategories.count

        // Then
        #expect(ongoing == ["類別 001", "類別 002", "類別 003", "類別 004", "類別 005"])
        #expect(closedCount == 295)
    }
}

// MARK: - Nested Types

private extension BLUITestSeedCategoryFilterTests {

    /// 讀回的測試種子資料組合
    struct SeededDataset {

        /// 開團清單
        let campaigns: [Campaign]

        /// 訂單清單
        let orders: [LedgerOrder]

        /// 商品類別清單
        let categories: [String]

        /// 開團中的訂單使用的類別；開團中是狀態為進行中，而且收單日還沒到
        var ongoingCategories: Set<String> {
            let ongoingCampaigns = campaigns.filter { campaign in
                guard campaign.status == .ongoing else {
                    return false
                }
                return campaign.closeDate.map { $0 > TestEnvironment().fixedNow } ?? true
            }
            let ongoingNames = Set(ongoingCampaigns.map(\.name))
            let ongoingOrders = orders.filter { !ongoingNames.isDisjoint(with: $0.campaignNames) }
            return Set(ongoingOrders.flatMap(\.categories))
        }

        /// 主檔與訂單的類別裡，沒有開團中的訂單使用的類別
        var closedCategories: Set<String> {
            Set(categories).union(orders.flatMap(\.categories)).subtracting(ongoingCategories)
        }
    }
}

// MARK: - Private Method

private extension BLUITestSeedCategoryFilterTests {

    /// 寫入指定情境至獨立測試 container 並讀回種子資料
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Returns: 讀回後轉成領域型別的開團、訂單與商品類別名稱
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    /// - Note: 訂單與開團依識別值排序，讓讀回結果的順序與寫入時一致
    func seedAndReadBack(_ profile: BLUITestSeedProfile) throws -> SeededDataset {
        let container = TestContainerCreationLock().withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)
        seedData.seed(profile, referenceDate: environment.fixedNow)
        try seedContext.save()

        let context = ModelContext(container)
        let campaigns = try context.fetch(FetchDescriptor<CampaignRecord>())
            .map { try $0.toDomain() }
            .sorted { lhs, rhs in lhs.id < rhs.id }
        let orders = try context.fetch(FetchDescriptor<OrderRecord>())
            .map { try $0.toDomain() }
            .sorted { lhs, rhs in lhs.id < rhs.id }
        let categories = try context.fetch(FetchDescriptor<CategoryRecord>()).map(\.name)
        return SeededDataset(campaigns: campaigns, orders: orders, categories: categories)
    }
}

#endif
