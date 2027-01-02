package com.leoho.buyledger.shared.bridge

/** 建立全域容器的結果 */
public enum class SharedStartResult {

    /** 這次呼叫建立了全域容器 */
    STARTED,

    /** 先前已經建立過，這次呼叫沒有作用；代表呼叫端的程式有誤 */
    ALREADY_STARTED,
}
