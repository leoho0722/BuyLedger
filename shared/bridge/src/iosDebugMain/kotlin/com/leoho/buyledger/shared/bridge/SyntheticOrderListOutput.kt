package com.leoho.buyledger.shared.bridge

/** 合成訂單清單交給父層的輸出 */
public sealed interface SyntheticOrderListOutput {

    /**
     * 已經儲存
     *
     * @property note 去掉頭尾空白的自由文字
     */
    public data class Saved(val note: String) : SyntheticOrderListOutput
}
