package com.leoho.buyledger.shared.coremodel

/** 產生訂單與開團等紀錄的識別碼；測試以固定的實作取代 */
public fun interface IdGenerator {

    /**
     * 產生一個新的識別碼
     *
     * @return 識別碼，格式和 Swift 的 `UUID().uuidString` 相同 (大寫)
     */
    public fun newId(): String
}
