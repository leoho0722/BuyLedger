package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementState
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.makePaymentMethodManagementStore
import org.koin.core.Koin

/**
 * 建立付款方式管理畫面的 Store
 *
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildPaymentMethodManagementStore():
    Store<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput> =
    makePaymentMethodManagementStore(
        runtime = get(),
        lookups = get<LedgerQueries>().lookups,
        edits = get(),
    )
