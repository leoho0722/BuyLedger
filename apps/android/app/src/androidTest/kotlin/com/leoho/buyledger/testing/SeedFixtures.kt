package com.leoho.buyledger.testing

import java.time.ZoneId
import kotlin.time.Instant

/**
 * 測試會用到的種子內容，值和 `shared/debug-support` 的種子相同；只列多個測試共用的
 *
 * 種子的日期由 [NOW] 往前推算，測試要以 [NOW] 與 [TIME_ZONE] 開始行程，月份與「今天」才和這裡的說明相同
 */
object SeedFixtures {

    /** 種子的「今天」，2026 年 4 月 30 日零點 (UTC) */
    val NOW: Instant = Instant.parse("2026-04-30T00:00:00Z")

    /** 種子的日期使用的時區 */
    val TIME_ZONE: ZoneId = ZoneId.of("UTC")

    /** 訂單編號與客戶 */
    object Orders {

        /** `MINIMAL_ORDERS` 當天的訂單：林書宇、已確認、來源蝦皮、付款方式信用卡 */
        const val MINIMAL_TODAY = "UITEST-MIN-001"

        /** `MINIMAL_ORDERS` 前一天的訂單：Mika 周、集運中 */
        const val MINIMAL_YESTERDAY = "UITEST-MIN-002"

        /** `MINIMAL_ORDERS` 7 天前的訂單：Ariel 陳、已交付 */
        const val MINIMAL_LAST_WEEK = "UITEST-MIN-003"

        /** `FULL_ORDERS` 最新的訂單：林書宇、集運中、韓元 */
        const val FULL_LATEST = "BL-2604-018"

        /** `FULL_ORDERS` 林書宇的另一筆訂單，和 [FULL_LATEST] 同名 */
        const val FULL_SAME_CUSTOMER = "BL-2604-012"

        /** `FULL_ORDERS` 由 [FULL_MERGED_SOURCES] 合併而成的訂單 */
        const val FULL_MERGED = "BL-2604-011"

        /** [FULL_MERGED] 的來源編號；帳本裡沒有這兩筆訂單 */
        val FULL_MERGED_SOURCES = listOf("BL-2603-905", "BL-2603-906")

        /** `PAYMENT_METHOD_CORRECTION` 使用無卡付款並帶折抵與補款的訂單 */
        const val PAYMENT_METHOD_CORRECTION = "UITEST-PMC-001"

        /** `MERGE_CANDIDATES` 發起合併的訂單 */
        const val MERGE_PRIMARY = "UITEST-MRG-001"

        /** `MERGE_CANDIDATES` 可以合併的另外兩筆訂單 */
        val MERGE_CANDIDATES = listOf("UITEST-MRG-002", "UITEST-MRG-003")

        /** `PHOTOS` 有 5 張照片的訂單：Joyce 黃 */
        const val WITH_PHOTOS = "UITEST-PHT-001"

        /** `REVENUE_ATTRIBUTION` 的兩筆來源訂單 */
        val REVENUE_SOURCES = listOf("UITEST-REV-001", "UITEST-REV-002")

        /** `REVENUE_ATTRIBUTION` 合併的結果 */
        const val REVENUE_RESULT = "UITEST-REV-RESULT"

        /** `CATEGORY_FILTER` 的全部訂單 */
        val CATEGORY_FILTER_ALL = (1..10).map { "UITEST-CF-${it.toString().padStart(length = 3, padChar = '0')}" }

        /** `CATEGORY_FILTER` 以本月、信用卡、美妝與書籍篩選的結果 */
        val CATEGORY_FILTER_MATCHES = listOf("UITEST-CF-001", "UITEST-CF-004", "UITEST-CF-007", "UITEST-CF-010")

        /** `CATEGORY_FILTER_LARGE` 選取 [Lookups.LARGE_FIRST_CATEGORY] 與 [Lookups.LARGE_LAST_CATEGORY] 的結果 */
        val CATEGORY_FILTER_LARGE_MATCHES = listOf("UITEST-CFL-001", "UITEST-CFL-300")
    }

    /** 開團編號與名稱 */
    object Campaigns {

        /** `CAMPAIGNS_WITH_ORDERS` 進行中的四月韓國團，應收 $16,780、已收 $11,800 */
        const val KOREA_ID = "CMP-SAMPLE-KR-APR"

        /** [KOREA_ID] 的名稱 */
        const val KOREA_NAME = "四月韓國團"

        /** [KOREA_ID] 已收款的客戶 */
        val KOREA_PAID_CUSTOMERS = listOf("林書宇", "Joyce 黃")

        /** [KOREA_ID] 未收款的客戶 */
        const val KOREA_UNPAID_CUSTOMER = "Mika 周"

        /** `CAMPAIGNS_WITH_ORDERS` 已收單並結算的三月日本團 */
        const val JAPAN_ID = "CMP-SAMPLE-JP-MAR"

        /** [JAPAN_ID] 的名稱 */
        const val JAPAN_NAME = "三月日本團"

        /** `REVENUE_ATTRIBUTION` 的兩個開團 */
        val REVENUE_NAMES = listOf("營收驗收美妝團", "營收驗收服飾團")

        /** `CATEGORY_FILTER` 進行中的兩個開團 */
        val CATEGORY_FILTER_ONGOING_NAMES = listOf("分類驗收進行中甲", "分類驗收進行中乙")

        /** `CATEGORY_FILTER` 已收單的開團 */
        const val CATEGORY_FILTER_CLOSED_NAME = "分類驗收已收團丙"
    }

    /** 主檔的名稱，`LOOKUPS_ONLY` 等含主檔的種子都有 */
    object Lookups {

        /** 商品類別 */
        val CATEGORIES = listOf("美妝", "服飾", "精品", "生活雜貨")

        /** 對帳狀態 */
        val RECONCILIATION_STATUSES = listOf("待對帳", "對帳成功", "對帳失敗")

        /** 收取平台手續費 5%、接受信用卡 (金流手續費 2%) 的訂單來源 */
        const val SHOPEE = "蝦皮"

        /** 接受信用卡 (金流手續費 2.75%) 的訂單來源 */
        const val OFFICIAL_SITE = "官方網站"

        /** 只接受銀行轉帳的訂單來源 */
        const val INSTAGRAM = "Instagram"

        /** 沒有費用也沒有限制付款方式的訂單來源 */
        const val COMMUNITY = "代購社團"

        /** [SHOPEE] 與 [OFFICIAL_SITE] 都接受的付款方式 */
        const val CREDIT_CARD = "信用卡"

        /** [INSTAGRAM] 唯一接受的付款方式，有銀行轉帳的分類 */
        const val BANK_TRANSFER = "銀行轉帳"

        /** 有無卡的分類、沒有任何訂單來源接受的付款方式 */
        const val CARDLESS = "無卡"

        /** 新訂單自動帶入、預設 1.5% 的費用項目 */
        const val CARD_FEE = "刷卡手續費"

        /** 由 [SHOPEE] 帶入的費用項目，預設值是 0 */
        const val PLATFORM_FEE = "平台手續費"

        /** 由付款方式帶入的費用項目，預設值是 0 */
        const val PAYMENT_FEE = "金流手續費"

        /** 不自動帶入、預設 30 元的固定金額費用項目 */
        const val PACKAGING_FEE = "包材費"

        /** `CATEGORY_FILTER` 名稱最長的類別 */
        const val LONG_CATEGORY = "aespa Lemonade QQ 音樂限定禮包"

        /** `CATEGORY_FILTER_LARGE` 第一個類別，屬於進行中的開團 */
        const val LARGE_FIRST_CATEGORY = "類別 001"

        /** `CATEGORY_FILTER_LARGE` 最後一個類別，不屬於進行中的開團 */
        const val LARGE_LAST_CATEGORY = "類別 300"
    }
}
