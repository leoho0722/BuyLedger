package com.leoho.buyledger.shared.capabilities

/** 平台讀取建置時帶入的金鑰的能力 */
public interface BuiltInCredentialReader {

    /**
     * 讀取一把內建金鑰
     *
     * 可能在任何執行緒呼叫，包含主執行緒，實作不可等待或切換 actor
     *
     * @param name 金鑰的設定名稱，例如 `ANTHROPIC_API_KEY`
     * @return 金鑰；沒有設定時為 `null`
     */
    public fun read(name: String): SecretText?
}
