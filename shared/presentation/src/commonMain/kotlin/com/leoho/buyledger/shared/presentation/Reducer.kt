package com.leoho.buyledger.shared.presentation

/**
 * 一個畫面的邏輯：依賴以建構子注入，不讀取全域狀態
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 */
public interface Reducer<S : Any, I : Any, O : Any> {

    /**
     * [Store] 建立時的狀態
     *
     * 由注入的依賴同步算出，不可丟出例外
     *
     * @return 初始狀態
     */
    public fun initialState(): S

    /**
     * 處理一個意圖；純函式，不可有副作用
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動或取消的副作用與要送出的輸出
     */
    public fun reduce(state: S, intent: I): Next<S, I, O>
}

/**
 * 處理一個意圖的結果
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @property state 新的狀態
 * @property effects 依序啟動或取消的副作用
 * @property outputs 依序交給父層的輸出
 */
public class Next<out S : Any, out I : Any, out O : Any>(
    public val state: S,
    public val effects: List<Effect<I>> = emptyList(),
    public val outputs: List<O> = emptyList(),
)
