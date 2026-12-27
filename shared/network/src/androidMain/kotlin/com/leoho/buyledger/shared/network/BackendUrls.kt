package com.leoho.buyledger.shared.network

/**
 * 後端每個路由的網址
 *
 * 只能由 [forHost] 建立：主機名稱不能使用時沒有這個物件，也就送不出請求
 *
 * @property host 檢查過的主機名稱
 */
internal class BackendUrls private constructor(private val host: String) {

    /**
     * 組出一個路由的網址
     *
     * @param route 要呼叫的路由
     * @return HTTPS 網址
     */
    fun url(route: BackendRoute): String = "https://$host/v1/${route.path}"

    /** 檢查主機名稱 */
    companion object {

        /** 主機名稱的寫法：以點分隔的英數與連字號，沒有連接埠、路徑與帳號 */
        private val hostPattern = Regex("[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)*")

        /**
         * 以設定的主機建立網址
         *
         * @param host 建置設定的主機名稱
         * @return 各路由的網址；[host] 是空的或不是主機名稱的寫法時為 `null`，不帶設定的內容
         */
        fun forHost(host: String): BackendUrls? = if (hostPattern.matches(host)) BackendUrls(host) else null
    }
}
