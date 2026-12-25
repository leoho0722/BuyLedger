package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder

/** 畫面上的訂單編號最多顯示的字元數 */
private const val DISPLAY_ID_LENGTH = 15

/** 顯示用的訂單編號短碼，取編號的前 15 個字元；編號只有英數與連字號 */
public val LedgerOrder.displayId: String
    get() = id.take(DISPLAY_ID_LENGTH)
