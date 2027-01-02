package com.leoho.buyledger.shared.network

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull

/** 測試 [BackendUrls] 組出的網址與主機名稱的檢查 */
class BackendUrlsTest {

    /** 驗證每個路由都是設定的主機加上契約的路徑 */
    @Test
    fun forHost_可用的主機_組出每個路由的網址() {
        // Given
        val urls = assertNotNull(BackendUrls.forHost("api-1.Example.invalid"))

        // When
        val addresses = listOf(
            BackendRoute.ExchangeRates("TWD"),
            BackendRoute.ExchangeRates("A/?#"),
            BackendRoute.Currencies,
            BackendRoute.AIModels,
            BackendRoute.AICredentials(body = "{}"),
        ).map(urls::url)

        // Then
        val expected = listOf(
            "https://api-1.Example.invalid/v1/exchange-rates/TWD",
            "https://api-1.Example.invalid/v1/exchange-rates/A%2F%3F%23",
            "https://api-1.Example.invalid/v1/currencies",
            "https://api-1.Example.invalid/v1/ai-models",
            "https://api-1.Example.invalid/v1/ai-credentials",
        )
        assertEquals(expected, addresses)
    }

    /** 驗證主機是空的或含有主機名稱不允許的字元時沒有網址可以使用 */
    @Test
    fun forHost_空的或含不允許的字元_沒有網址() {
        // Given
        val hosts = listOf(
            "",
            " ",
            ".",
            "api..example.invalid",
            "api.example.invalid.",
            "api example.invalid",
            " api.example.invalid",
            "api.example.invalid\n",
            "api.example.invalid\u0000",
            "https://api.example.invalid",
            "api.example.invalid/v1",
            "api.example.invalid:443",
            "user@api.example.invalid",
            "api.example.invalid?a=1",
            "api.example.invalid#a",
            "api%2eexample.invalid",
            "api_1.example.invalid",
            "後端.example.invalid",
        )

        // When
        val accepted = hosts.filter { BackendUrls.forHost(it) != null }

        // Then
        assertEquals(emptyList(), accepted)
    }
}
