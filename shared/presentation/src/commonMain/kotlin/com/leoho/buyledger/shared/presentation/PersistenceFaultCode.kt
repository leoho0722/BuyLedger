package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.data.PersistenceFailure

/** 記進 log 的失敗種類；不帶失敗的內容，它可能含有名稱 */
internal val PersistenceFailure.faultCode: String
    get() = "${this::class.simpleName}"
