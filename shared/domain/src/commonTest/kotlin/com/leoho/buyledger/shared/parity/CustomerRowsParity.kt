@file:UseSerializers(CustomerTierSerializer::class, DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.domain.CustomerRow
import com.leoho.buyledger.shared.domain.CustomerRows
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Two customers with equal totals
/** 客戶名單 */
internal object CustomerRowsParity :
    ParitySubject<CustomerRowsParity.Input, CustomerRowsParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 把訂單彙總成客戶名單
     *
     * @param input 案例的輸入
     * @return 客戶名單，依累計消費由高到低排列
     */
    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        return Expected(CustomerRows.build(orders, parityNameCollator()).map(::Row))
    }

    /**
     * 案例的輸入
     *
     * @property orders 全部訂單
     */
    @Serializable
    class Input(val orders: List<ParityOrder>)

    /**
     * 客戶名單的計算結果
     *
     * @property rows 每位客戶一列，依累計消費由高到低排列，消費相同時依名稱
     */
    @Serializable
    class Expected(private val rows: List<Row>)

    /**
     * 客戶名單的一列，對照檔的形式
     *
     * @property initials 顯示在頭像上的姓名縮寫
     * @property lastOrderDateEpochMillis 最近一筆訂單的日期，Unix 紀元起算的毫秒數，不限計入營收的訂單
     * @property name 客戶名稱
     * @property orderCount 計入營收的訂單筆數
     * @property tier 客戶分級
     * @property totalSpent 累計消費
     */
    @Serializable
    class Row(
        private val initials: String,
        private val lastOrderDateEpochMillis: Long,
        private val name: String,
        private val orderCount: Int,
        private val tier: CustomerTier,
        private val totalSpent: BigDecimal,
    ) {
        /**
         * 由 [CustomerRow] 轉成對照檔的形式
         *
         * @param row 要轉換的客戶列
         */
        constructor(row: CustomerRow) : this(
            initials = row.initials,
            lastOrderDateEpochMillis = row.lastOrderDate.toEpochMilliseconds(),
            name = row.name,
            orderCount = row.orderCount,
            tier = row.tier,
            totalSpent = row.totalSpent,
        )
    }
}
