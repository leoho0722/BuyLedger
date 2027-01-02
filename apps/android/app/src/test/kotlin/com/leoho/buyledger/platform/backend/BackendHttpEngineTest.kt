package com.leoho.buyledger.platform.backend

import io.ktor.client.HttpClient
import io.ktor.client.engine.okhttp.OkHttpConfig
import io.ktor.client.request.header
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import kotlinx.coroutines.test.runTest
import okhttp3.OkHttpClient
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.SocketException
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.concurrent.thread
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試正式的 HTTP engine；請求送往本機的假伺服器，不連到外部 */
class BackendHttpEngineTest {

    /** 驗證回應是轉址時，帶憑證與內容的請求不會送往新的位置 */
    @Test
    fun makeHttpEngine_回應是轉址_不送往新的位置() = runTest {
        for (statusCode in listOf(301, 302, 303, 307, 308)) {
            RedirectingServer(statusCode).use { server ->
                // Given
                val engine = makeHttpEngine()
                // 用戶端也有自己的轉址處理，一併關閉，結果才只取決於 engine
                val client = HttpClient(engine) { followRedirects = false }

                // When
                val response = client.post(server.url) {
                    header("x-api-key", "fake-key")
                    setBody("{}")
                }

                // Then
                assertEquals(statusCode, response.status.value)
                assertEquals(listOf("POST /start"), server.requests, "statusCode=$statusCode")
                client.close()
                engine.close()
            }
        }
    }

    /** 驗證等待下一段資料的上限是 60 秒，模型思考較久時 AI 摘要不會中斷 */
    @Test
    fun makeHttpEngine_讀取逾時_是60秒() = runTest {
        RedirectingServer(statusCode = 302).use { server ->
            // Given
            val engine = makeHttpEngine()
            var configured: OkHttpClient? = null
            // 第一個請求才會套用設定，後加的設定拿得到最後的結果
            (engine.config as OkHttpConfig).config { configured = build() }
            val client = HttpClient(engine) { followRedirects = false }

            // When
            client.post(server.url)

            // Then
            assertEquals(60_000, configured?.readTimeoutMillis)
            client.close()
            engine.close()
        }
    }
}

/**
 * 每個請求都回應轉址的本機伺服器
 *
 * @property statusCode 回應的狀態碼
 */
private class RedirectingServer(private val statusCode: Int) : AutoCloseable {

    /** 收到的請求，每一筆是方法與路徑 */
    val requests: List<String>
        get() = received

    /** 送出第一個請求的網址 */
    val url: String
        get() = "http://${socket.inetAddress.hostAddress}:${socket.localPort}/start"

    /** 監聽的連接埠，由系統選擇 */
    private val socket = ServerSocket(0, 0, InetAddress.getLoopbackAddress())

    /** [requests] 的內容，由 [worker] 寫入 */
    private val received = CopyOnWriteArrayList<String>()

    /** 逐一回應連線，伺服器關閉時結束 */
    private val worker = thread(isDaemon = true) {
        try {
            while (true) socket.accept().use(::answer)
        } catch (_: SocketException) {
            // `close()` 會讓等待中的 `accept()` 丟出錯誤
        }
    }

    /** 停止接受連線 */
    override fun close() {
        socket.close()
        worker.join()
    }

    /**
     * 讀完一個請求並回應轉址
     *
     * @param connection 用戶端的連線
     */
    private fun answer(connection: Socket) {
        val reader = connection.getInputStream().bufferedReader()
        received += reader.readLine().substringBeforeLast(' ')
        val headers = generateSequence { reader.readLine().ifEmpty { null } }.toList()
        val length = headers
            .firstOrNull { it.startsWith("Content-Length:", ignoreCase = true) }
            ?.substringAfter(':')
            ?.trim()
            ?.toInt() ?: 0
        // 內容沒有讀完就關閉連線時，用戶端收不到回應
        repeat(length) { reader.read() }
        connection.getOutputStream().write(
            "HTTP/1.1 $statusCode Redirect\r\nLocation: /next\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                .toByteArray(),
        )
    }
}
