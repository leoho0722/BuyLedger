//
//  LaunchOptions.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import Foundation

/// 描述一次 App 啟動的前置條件，並序列化為 App 測試掛鉤與 UIKit 系統使用的啟動參數
struct LaunchOptions {

    // MARK: - Properties

    /// 空資料庫 + 預設語言的最小啟動條件
    static let `default` = LaunchOptions()

    /// 要注入的種子資料組合
    var seed: SeedProfile = .empty

    /// 覆寫的參考時間，`nil` 代表沿用 App 端預設 (2026-04-30T00:00:00Z)
    var referenceDate: Date?

    /// 覆寫的 App 內語言，`nil` 代表沿用預設語言 (正體中文)
    var language: Language?

    /// 覆寫的 UIKit 系統字級，`nil` 代表沿用系統設定
    ///
    /// - Note: 這是 UIKit 系統參數，不經 `BLUITestConfiguration` 解析
    var contentSizeCategory: ContentSizeCategory?

    /// 行事曆權限的模擬結果
    var calendarAccess: CalendarAccess = .granted

    /// 要模擬的載入失敗情境，`nil` 代表不模擬失敗
    var loadFailure: LoadFailure?

    /// 是否讓四種主檔的新增、刪除與改名寫入失敗
    var shouldFailLookupWrites = false

    /// 是否在新增送出後才依序讓商品類別刪除與新增失敗
    var shouldStaggerCategoryWriteFailures = false

    /// 是否讓開團的儲存與刪除寫入失敗
    var shouldFailCampaignWrites = false

    /// 是否讓訂單刪除寫入失敗
    var shouldFailOrderDeletion = false

    /// 覆寫的預設幣別三碼代號，`nil` 代表沿用預設
    var defaultCurrencyCode: String?

    /// 覆寫的每月利潤目標 (TWD)，`nil` 代表沿用預設
    var monthlyProfitGoalTWD: Int?

    /// 是否開啟 AI 商品明細總結，開啟後 AI 走固定輸出的替身
    var shouldUseAISummary: Bool = false

    /// 啟動時是否已經存過自填的 AI 摘要金鑰
    var hasOwnAIKey: Bool = false

    /// App 鎖定是否於啟動時已開啟，開啟時鎖定相關測試不必先走一遍設定頁
    var isAppLockEnabled: Bool = false

    /// 還沒選過要不要收集紀錄時是否顯示同意頁；預設記為不同意，直接進入主內容
    var showsOnboarding: Bool = false

    /// 開啟網頁時是否改成在提示框顯示網址；預設照常開啟瀏覽器
    var showsOpenedAddress: Bool = false

    /// 本機驗證替身的情境
    var biometricScenario: BiometricScenario = .success

    /// UI 測試資料庫的儲存方式
    var persistenceMode: PersistenceMode = .inMemory

    /// 是否清除本機測試資料庫 (`-BLUITestResetPersistentStore`)；只在使用本機資料庫時有效
    var shouldResetPersistentStore = false

    /// 是否讓上一次啟動留下的共用資料庫打不開 (`-BLUITestDamageSharedDatabase`)；
    /// 只在使用本機資料庫並指定 `Migration.switched` 時有效
    var shouldDamageSharedDatabase = false

    /// 是否保留 UIView 動畫 (`-BLUITestKeepViewAnimations`)；只給驗證關閉後接著呈現提示或確認框的測試使用
    var shouldKeepViewAnimations = false

    /// 訂單或匯率讀取失敗前等待的秒數
    var readDelaySeconds: Int = 8

    /// 啟動時的資料遷移從哪一種狀況開始，`nil` 代表不經過遷移，種子直接寫進共用資料庫
    ///
    /// - Note: 只有要驗證匯入、切換或第一次安裝的測試才指定
    var migration: Migration?
}

// MARK: - Nested Types

extension LaunchOptions {

    /// 種子資料組合，`rawValue` 對齊 App 端 `BLUITestSeedProfile`
    enum SeedProfile: String {

        /// 完全空的資料庫
        case empty

        /// 只有主檔 (訂單來源、商品類別、付款方式、對帳狀態)
        case lookupsOnly

        /// 主檔加 3 筆訂單，日期涵蓋今天、昨天、七天前
        case minimalOrders

        /// 主檔加完整訂單集合，涵蓋多種狀態
        case fullOrders

        /// 一筆使用無卡付款方式並帶無卡折抵與補款的訂單，供清除無卡旗標後的回溯重算驗收
        case paymentMethodCorrection

        /// 2 筆來源訂單與 1 筆合併結果，供營收歸屬跨畫面一致性驗收
        case revenueAttribution

        /// 完整訂單再加已指派開團的訂單
        case campaignsWithOrders

        /// 同客戶同幣別的可合併候選訂單
        case mergeCandidates

        /// 兩筆可合併訂單的照片合計超過上限
        case mergePhotos

        /// 一筆帶滿張照片的訂單
        case photos

        /// 多位客戶且金額落差明顯，供排行斷言
        case customerRanking

        /// 橫跨十二個月、每月至少一筆，供走勢與熱力圖斷言
        case insightsRange

        /// 類別篩選的一般情境，開團中與已收單類別各至少一個，供多選與套用流程斷言
        case categoryFilter

        /// 類別篩選的大量情境，300 個商品類別與 30 種付款方式，供捲動與搜尋斷言
        case categoryFilterLarge
    }

    /// App 內語言，`rawValue` 對齊 App 端 `AppLanguage`
    enum Language: String {

        /// 正體中文
        case traditionalChinese

        /// 英文
        case english
    }

    /// UIKit 系統字級，`rawValue` 傳給 `-UIPreferredContentSizeCategoryName`
    enum ContentSizeCategory: String {

        /// App 支援的最大輔助字級
        case accessibilityExtraLarge = "UICTContentSizeCategoryAccessibilityXL"

        /// 最大輔助字級
        case accessibilityExtraExtraExtraLarge = "UICTContentSizeCategoryAccessibilityXXXL"
    }

    /// 行事曆權限的模擬結果，`rawValue` 對齊 App 端 `BLUITestConfiguration` 接受的值
    enum CalendarAccess: String {

        /// 授予完整權限
        case granted

        /// 拒絕權限
        case denied
    }

    /// 本機驗證替身的情境，`rawValue` 對齊 App 端 `BLUITestBiometricScenario`
    enum BiometricScenario: String {

        /// 本機驗證一律成功
        case success

        /// 本機驗證延遲後成功，讓解鎖發生在啟動的資料讀取進行中
        case successDelayed

        /// 本機驗證一律失敗
        case failure
    }

    /// UI 測試資料庫的儲存方式
    enum PersistenceMode: String {

        /// 每次啟動建立新的記憶體資料庫
        case inMemory

        /// 使用可跨 App 重啟讀取的本機資料庫
        case persistent
    }

    /// 載入失敗情境，傳給啟動參數的值對齊 App 端 `BLUITestLoadFailure`
    struct LoadFailure: Sendable {

        /// 訂單載入每次都失敗
        static let orders = LoadFailure(target: .orders)

        /// 訂單只有第一次讀取先延遲再失敗，重試即成功
        static let ordersFirstReadOnly = LoadFailure(
            target: .orders,
            isFirstReadOnly: true,
            isDelayed: true
        )

        /// 訂單每次讀取都先延遲再失敗，用來驗證讀取中離開畫面
        static let ordersDelayed = LoadFailure(target: .orders, isDelayed: true)

        /// 開團載入失敗
        static let campaigns = LoadFailure(target: .campaigns)

        /// 主檔載入失敗
        static let lookups = LoadFailure(target: .lookups)

        /// 匯率每次讀取都先延遲再失敗，用來驗證讀取中切分頁
        static let exchangeRatesDelayed = LoadFailure(target: .exchangeRates, isDelayed: true)

        /// 從未取得 AI 模型選單，每次讀取都失敗
        static let aiModels = LoadFailure(target: .aiModels)

        /// 只有第一次取得 AI 模型選單失敗，重試即成功
        static let aiModelsFirstReadOnly = LoadFailure(target: .aiModels, isFirstReadOnly: true)

        /// 失敗的是哪一種讀取
        let target: Target

        /// 是否只有第一次讀取失敗
        var isFirstReadOnly = false

        /// 失敗之前是否先延遲
        var isDelayed = false

        /// 傳給 `-BLUITestLoadFailure` 的值
        var argument: String {
            if isFirstReadOnly {
                return target.rawValue + "FirstReadOnly"
            }
            if isDelayed {
                return target.rawValue + "Delayed"
            }
            return target.rawValue
        }

        /// 讀取的種類
        enum Target: String {

            /// 訂單
            case orders

            /// 開團
            case campaigns

            /// 主檔
            case lookups

            /// 匯率
            case exchangeRates

            /// AI 模型選單
            case aiModels
        }
    }

    /// 啟動時的資料遷移，`rawValue` 對齊 App 端 `BLUITestMigration`
    enum Migration: String {

        /// 種子寫進 SwiftData，主內容出現之前匯入完成並改以共用資料庫為主
        case switched

        /// 使用檔案資料庫並回報沒有可用空間，切換中止而顯示阻擋畫面
        case notSwitched

        /// 裝置上沒有任何資料庫與遷移紀錄，和第一次安裝相同；不寫入種子
        case newInstallation
    }
}

// MARK: - Computed Properties

extension LaunchOptions {

    /// 傳給受測 App 的啟動參數，即序列化後的 `XCUIApplication.launchArguments`
    var launchArguments: [String] {
        var arguments = ["-BLUITest", "-BLUITestSeed", seed.rawValue]

        if let referenceDate {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            arguments += ["-BLUITestNow", formatter.string(from: referenceDate)]
        }
        if let language {
            arguments += ["-BLUITestLanguage", language.rawValue]
        }
        if let contentSizeCategory {
            arguments += ["-UIPreferredContentSizeCategoryName", contentSizeCategory.rawValue]
        }
        arguments += ["-BLUITestCalendarAccess", calendarAccess.rawValue]
        arguments += ["-BLUITestLoadFailure", loadFailure?.argument ?? "none"]
        if loadFailure?.isDelayed == true {
            arguments += ["-BLUITestReadDelaySeconds", String(readDelaySeconds)]
        }
        if shouldFailLookupWrites {
            arguments.append("-BLUITestLookupWriteFailure")
        }
        if shouldStaggerCategoryWriteFailures {
            arguments.append("-BLUITestStaggerCategoryWriteFailures")
        }
        if shouldFailCampaignWrites {
            arguments.append("-BLUITestCampaignWriteFailure")
        }
        if shouldFailOrderDeletion {
            arguments.append("-BLUITestOrderDeleteFailure")
        }
        if let defaultCurrencyCode {
            arguments += ["-BLUITestDefaultCurrency", defaultCurrencyCode]
        }
        if let monthlyProfitGoalTWD {
            arguments += ["-BLUITestMonthlyGoal", String(monthlyProfitGoalTWD)]
        }
        if shouldUseAISummary {
            arguments.append("-BLUITestAiSummary")
        }
        if hasOwnAIKey {
            arguments.append("-BLUITestOwnAiKey")
        }
        if isAppLockEnabled {
            arguments.append("-BLUITestAppLockEnabled")
        }
        if showsOnboarding {
            arguments.append("-BLUITestOnboarding")
        }
        if showsOpenedAddress {
            arguments.append("-BLUITestShowOpenedAddress")
        }
        arguments += ["-BLUITestBiometricScenario", biometricScenario.rawValue]
        if persistenceMode != .inMemory {
            arguments += ["-BLUITestPersistence", persistenceMode.rawValue]
        }
        if shouldResetPersistentStore {
            arguments.append("-BLUITestResetPersistentStore")
        }
        if shouldDamageSharedDatabase {
            arguments.append("-BLUITestDamageSharedDatabase")
        }
        if shouldKeepViewAnimations {
            arguments.append("-BLUITestKeepViewAnimations")
        }
        if let migration {
            arguments += ["-BLUITestMigration", migration.rawValue]
        }

        return arguments
    }

    /// 延遲讀取失敗情境等待畫面出現的秒數
    ///
    /// - Note: 固定加 7 秒，涵蓋 App 啟動與根層主檔目錄讀取時間
    var delayedReadFailureTimeout: TimeInterval {
        TimeInterval(readDelaySeconds) + 7
    }
}
