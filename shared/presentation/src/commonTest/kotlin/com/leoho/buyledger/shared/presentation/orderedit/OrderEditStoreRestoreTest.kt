package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 第一個表單的新增或合併使用的訂單編號 */
private const val SAVED_ORDER_ID = "BL-DRAFT-ID1"

/** 測試還原儲存途中產生的草稿：已經寫入時直接結束，沒有寫入時可以再次儲存 */
class OrderEditStoreRestoreTest {

    /** 驗證新增的訂單已經寫入時送出新增的輸出並結束，不再寫入，草稿的暫存照片也刪除 */
    @Test
    fun send_還原儲存中的新訂單而訂單已存在_結束而且不再寫入() = restoreNewOrderTest(
        reopen = { register(formOrder(id = SAVED_ORDER_ID)) },
    ) {
        // Given / When 開啟還原的表單
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertNull(content.editor)
        assertEquals(OrderDraftProgress.SAVED, assertNotNull(store.state.value.draft).progress)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated(SAVED_ORDER_ID)), takeOutputs())
        assertTrue(orderEdits.calls.isEmpty())
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
    }

    /** 驗證新增沒有寫入時恢復成表單，不自動送出，使用者再次儲存時以同一個編號寫入一次 */
    @Test
    fun send_還原儲存中的新訂單而訂單不存在_可以再次儲存() = restoreNewOrderTest(
        reopen = { stagedPhotos.existing.add("/staging/1.jpg") },
    ) {
        // Given
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("王小明", form.customerName)
        assertTrue(orderEdits.calls.isEmpty())
        assertTrue(takeOutputs().isEmpty())
        assertEquals(OrderDraftProgress.EDITING, assertNotNull(store.state.value.draft).progress)

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        val input = assertIs<OrderWriteCall.Create>(orderEdits.calls.single()).input
        assertEquals(SAVED_ORDER_ID, input.order.id)
        assertEquals(listOf<PhotoInput>(PhotoInput.Staged("/staging/1.jpg")), input.photos)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated(SAVED_ORDER_ID)), takeOutputs())
        assertEquals(emptyList(), stagedPhotos.discarded)
    }

    /** 驗證確認訂單有沒有寫入時讀取失敗，保留儲存中的草稿，重試成功後才結束 */
    @Test
    fun send_還原儲存中的草稿而讀取失敗_重試後結束() = restoreNewOrderTest(
        reopen = {
            register(formOrder(id = SAVED_ORDER_ID))
            orderEdits.readFailure = PersistenceFailure.DatabaseUnavailable
        },
    ) {
        // Given
        expectFault(StoreFaultKind.LOAD_FAILED)
        assertEquals(OrderEditPhase.LoadFailed, content.phase)
        assertEquals(OrderDraftProgress.SAVING, assertNotNull(store.state.value.draft).progress)
        orderEdits.readFailure = null

        // When
        send(OrderEditIntent.RetryRequested)

        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated(SAVED_ORDER_ID)), takeOutputs())
    }

    /** 驗證合併已經寫入而且兩筆來源都是已合併時，送出合併的輸出並結束，不再寫入 */
    @Test
    fun send_還原儲存中的合併而訂單已存在_結束而且不再寫入() = restoreMergeTest(
        reopen = {
            register(formOrder(id = SAVED_ORDER_ID))
            register(formOrder(id = "O1", status = OrderStatus.MERGED))
            register(formOrder(id = "O2", status = OrderStatus.MERGED))
        },
    ) {
        // Given / When 開啟還原的表單
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(
            listOf<OrderEditOutput>(OrderEditOutput.OrdersMerged(SAVED_ORDER_ID, listOf("O1", "O2"))),
            takeOutputs(),
        )
        assertTrue(orderEdits.calls.isEmpty())
    }

    /** 驗證合併後的訂單已存在，但有一筆來源不是已合併時，說明來源已變更，只能關閉而不再寫入 */
    @Test
    fun send_還原儲存中的合併而來源不是已合併_只能關閉() = restoreMergeTest(
        reopen = {
            register(formOrder(id = SAVED_ORDER_ID))
            register(formOrder(id = "O1", status = OrderStatus.MERGED))
            register(formOrder(id = "O2"))
        },
    ) {
        // Given
        assertEquals(OrderEditPhase.SourcesChanged, content.phase)

        // When
        send(OrderEditIntent.SaveTapped, OrderEditIntent.CancelTapped)

        // Then
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
        assertTrue(orderEdits.calls.isEmpty())
    }

    /** 驗證合併沒有寫入時恢復成表單，再次儲存時以同一個編號與原本的來源寫入一次 */
    @Test
    fun send_還原儲存中的合併而訂單不存在_可以再次儲存() = restoreMergeTest(
        reopen = {
            register(formOrder(id = "O1"))
            register(formOrder(id = "O2"))
        },
    ) {
        // Given
        assertEquals(OrderEditPhase.Editing, content.phase)

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        val call = assertIs<OrderWriteCall.Merge>(orderEdits.calls.single())
        assertEquals(SAVED_ORDER_ID, call.input.order.id)
        assertEquals(listOf("O1", "O2"), call.sources.map { it.id })
        assertEquals(
            listOf<OrderEditOutput>(OrderEditOutput.OrdersMerged(SAVED_ORDER_ID, listOf("O1", "O2"))),
            takeOutputs(),
        )
    }

    // spectra-scenario: android-app / The process ended while an edited order was being saved
    /** 驗證更換照片的編輯已經寫入時送出更新的輸出並結束，不說照片已經不在，也不再寫入 */
    @Test
    fun send_還原儲存中的編輯而內容已寫入_結束而且不再寫入() = restoreEditTest(
        reopen = { register(formOrder(customerName = "新名稱"), "a", "c") },
    ) {
        // Given / When 開啟還原的表單
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertNull(content.editor)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
        assertTrue(orderEdits.calls.isEmpty())
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
    }

    // spectra-scenario: android-app / The process ended before an edited order was written
    /** 驗證編輯沒有寫入時恢復成表單，不自動送出，再次儲存時沿用原本的基底與暫存照片 */
    @Test
    fun send_還原儲存中的編輯而內容沒有寫入_可以再次儲存() = restoreEditTest(
        reopen = {
            register(formOrder(), "a", "b")
            stagedPhotos.existing.add("/staging/1.jpg")
        },
    ) {
        // Given
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("新名稱", form.customerName)
        assertEquals(0, editor.photos.unavailableCount)
        assertTrue(orderEdits.calls.isEmpty())
        assertTrue(takeOutputs().isEmpty())

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        val call = assertIs<OrderWriteCall.SaveWithPhotos>(orderEdits.calls.single())
        assertEquals(formOrder(), call.base)
        assertEquals(listOf("a", "b"), call.basePhotoHashes)
        assertEquals(listOf(PhotoInput.Stored("a"), PhotoInput.Staged("/staging/1.jpg")), call.input.photos)
    }

    /** 驗證沒有寫入而且暫存照片已經清掉時，不當成已經寫入，表單說明少了一張照片 */
    @Test
    fun send_還原儲存中的編輯而暫存照片已清掉_說明少了照片() = restoreEditTest(
        reopen = { register(formOrder(), "a", "b") },
    ) {
        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(1, editor.photos.unavailableCount)
        assertTrue(takeOutputs().isEmpty())
    }

    /** 驗證照片換成同一張、欄位也改過的編輯已經寫入時同樣結束，不說照片已經不在 */
    @Test
    fun send_還原儲存中的編輯而照片換成同一張_欄位已寫入就結束() = restoreEditTest(
        reopen = { register(formOrder(customerName = "新名稱"), "a", "b") },
    ) {
        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
    }

    /** 驗證只把照片換成同一張時分不出有沒有寫入，恢復成表單並說明少了一張照片 */
    @Test
    fun send_還原儲存中的編輯而只把照片換成同一張_恢復成表單() = restoreTest(
        seed = OrderEditSeed.Existing("BL-001"),
        prepare = { replacePhotoWithSameImage() },
        reopen = { register(formOrder(), "a") },
    ) {
        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(1, editor.photos.unavailableCount)
        assertTrue(takeOutputs().isEmpty())
    }

    // spectra-scenario: android-app / The process ended after an edited order was saved and before its form closed
    /** 驗證已經存好才終止時直接結束，不讀資料庫判斷有沒有寫入，只把照片換成同一張時也一樣 */
    @Test
    fun send_還原存好的編輯而只把照片換成同一張_直接結束() = restoreTest(
        seed = OrderEditSeed.Existing("BL-001"),
        prepare = { replacePhotoWithSameImage() },
        isSaveFinished = true,
        reopen = {
            register(formOrder(), "a")
            orderEdits.readFailure = PersistenceFailure.DatabaseUnavailable
        },
    ) {
        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
        assertTrue(orderEdits.calls.isEmpty())
    }

    /** 驗證寫入之後訂單又有其他修改時恢復成表單，由再次儲存時的比對判斷衝突 */
    @Test
    fun send_還原儲存中的編輯而訂單又改過_照常開啟表單() = restoreEditTest(
        reopen = { register(formOrder(customerName = "新名稱", notes = "另一處的備註"), "a", "c") },
    ) {
        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("新名稱", form.customerName)
        assertTrue(takeOutputs().isEmpty())
    }

    /** 驗證沒有改照片的編輯已經寫入時同樣結束，不看照片 */
    @Test
    fun send_還原儲存中的編輯而且沒有改照片_內容相同就結束() = restoreTest(
        seed = OrderEditSeed.Existing("BL-001"),
        prepare = {
            register(formOrder(), "a")
            run()
            send(OrderEditIntent.CustomerNameChanged("新名稱"))
        },
        reopen = { register(formOrder(customerName = "新名稱"), "a") },
    ) {
        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
    }

    /** 驗證確認編輯有沒有寫入時讀取失敗，保留儲存中的草稿，重試成功後才結束 */
    @Test
    fun send_還原儲存中的編輯而讀取失敗_重試後結束() = restoreEditTest(
        reopen = {
            register(formOrder(customerName = "新名稱"), "a", "c")
            orderEdits.readFailure = PersistenceFailure.DatabaseUnavailable
        },
    ) {
        // Given
        expectFault(StoreFaultKind.LOAD_FAILED)
        assertEquals(OrderEditPhase.LoadFailed, content.phase)
        assertEquals(OrderDraftProgress.SAVING, assertNotNull(store.state.value.draft).progress)
        orderEdits.readFailure = null

        // When
        send(OrderEditIntent.RetryRequested)

        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
    }

    /**
     * 還原編輯 `BL-001` 途中的草稿：改了客戶名稱，照片由 `a`、`b` 改成 `a` 與一張新照片
     *
     * @param reopen 還原之前的設定
     * @param body 還原之後的測試內容
     * @return 測試結果
     */
    private fun restoreEditTest(reopen: OrderEditHarness.() -> Unit, body: OrderEditHarness.() -> Unit): TestResult =
        restoreTest(
            seed = OrderEditSeed.Existing("BL-001"),
            prepare = {
                register(formOrder(), "a", "b")
                run()
                send(
                    OrderEditIntent.CustomerNameChanged("新名稱"),
                    OrderEditIntent.PhotoRemoved("b"),
                    OrderEditIntent.PhotosImported(listOf(OrderPickedPhoto("P1", "/staging/1.jpg")), failedCount = 0),
                )
            },
            reopen = reopen,
            body = body,
        )

    /** 開啟 `BL-001` 並把唯一的照片換成同一張，其他欄位不變 */
    private fun OrderEditHarness.replacePhotoWithSameImage() {
        register(formOrder(), "a")
        run()
        send(
            OrderEditIntent.PhotoRemoved("a"),
            OrderEditIntent.PhotosImported(listOf(OrderPickedPhoto("P1", "/staging/1.jpg")), failedCount = 0),
        )
    }

    /**
     * 還原新增途中的草稿，草稿有一張暫存照片
     *
     * @param reopen 還原之前的設定
     * @param body 還原之後的測試內容
     * @return 測試結果
     */
    private fun restoreNewOrderTest(
        reopen: OrderEditHarness.() -> Unit,
        body: OrderEditHarness.() -> Unit,
    ): TestResult = restoreTest(
        seed = OrderEditSeed.New(campaignName = null),
        prepare = {
            run()
            fillRequiredFields()
            send(OrderEditIntent.PhotosImported(listOf(OrderPickedPhoto("P1", "/staging/1.jpg")), failedCount = 0))
        },
        reopen = reopen,
        body = body,
    )

    /**
     * 還原合併 `O1` 與 `O2` 途中的草稿
     *
     * @param reopen 還原之前的設定
     * @param body 還原之後的測試內容
     * @return 測試結果
     */
    private fun restoreMergeTest(reopen: OrderEditHarness.() -> Unit, body: OrderEditHarness.() -> Unit): TestResult =
        restoreTest(
            seed = OrderEditSeed.Merge("O1", "O2", keptPhotoHashes = emptyList()),
            prepare = {
                register(formOrder(id = "O1"))
                register(formOrder(id = "O2"))
                run()
            },
            reopen = reopen,
            body = body,
        )

    /**
     * 在第一個表單送出儲存並保存草稿，再以序列化過的草稿開啟第二個表單
     *
     * @param seed 開啟第一個表單的方式
     * @param prepare 送出儲存之前的操作
     * @param isSaveFinished 是否等儲存完成才保存草稿
     * @param reopen 還原之前的設定，決定第一個表單的寫入有沒有留下訂單
     * @param body 還原之後的測試內容
     * @return 測試結果
     */
    private fun restoreTest(
        seed: OrderEditSeed,
        prepare: OrderEditHarness.() -> Unit,
        isSaveFinished: Boolean = false,
        reopen: OrderEditHarness.() -> Unit,
        body: OrderEditHarness.() -> Unit,
    ): TestResult = runTest {
        val interrupted = OrderEditHarness(this, seed, preferenceCurrency = null)
        interrupted.prepare()
        interrupted.store.send(OrderEditIntent.SaveTapped)
        if (isSaveFinished) interrupted.run()
        val text = assertNotNull(interrupted.store.state.value.draft).encoded()
        interrupted.finish()

        val decoded = assertIs<OrderDraftDecoding.Decoded>(decodeOrderDraft(text))
        val restored = OrderEditHarness(this, OrderEditSeed.Restored(decoded.draft), preferenceCurrency = null)
        restored.reopen()
        restored.run()
        restored.body()
        restored.finish()
    }
}
