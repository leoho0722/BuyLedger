package com.leoho.buyledger.shared.capabilities

/** 平台開啟本 App 系統設定頁的能力 */
public interface SystemSettingsOpener {

    /** 開啟本 App 的系統設定頁，不等它顯示；可能在任何執行緒呼叫，實作不可等待 */
    public fun open()
}
