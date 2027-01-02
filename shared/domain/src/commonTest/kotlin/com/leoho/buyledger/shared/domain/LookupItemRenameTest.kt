package com.leoho.buyledger.shared.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 新名稱去掉頭尾空白，以及不需要改名的情況 */
class LookupItemRenameTest {

    /** 驗證只去掉頭尾的空白與換行，名稱中間的空白保留 */
    @Test
    fun normalizedNewName_新名稱含前後空白_回傳去除空白後的名稱() {
        // Given
        val newNames = listOf(" 新名稱 ", "\n新名稱\t", "  新 名稱  ")

        // When
        val normalizedNames = newNames.map { LookupItemRename("舊名稱", it).normalizedNewName }

        // Then
        assertEquals(listOf("新名稱", "新名稱", "新 名稱"), normalizedNames)
    }

    /** 驗證新名稱為空字串或只含空白與換行時不需要改名 */
    @Test
    fun normalizedNewName_新名稱為空白_回傳null() {
        // Given
        val newNames = listOf("", "   ", " \n\t ")

        // When
        val normalizedNames = newNames.map { LookupItemRename("舊名稱", it).normalizedNewName }

        // Then
        assertEquals(List(3) { null }, normalizedNames)
    }

    /** 驗證去掉頭尾空白後等於舊名稱時不需要改名 */
    @Test
    fun normalizedNewName_去除空白後與舊名稱相同_回傳null() {
        // Given
        val newNames = listOf("舊名稱", " 舊名稱 ", "\n舊名稱\t")

        // When
        val normalizedNames = newNames.map { LookupItemRename("舊名稱", it).normalizedNewName }

        // Then
        assertEquals(List(3) { null }, normalizedNames)
    }

    /** 驗證新舊名稱只有寫法不同時不需要改名 */
    @Test
    fun normalizedNewName_與舊名稱只差寫法_回傳null() {
        // Given
        val renames = listOf(
            LookupItemRename(COMPOSED_NAME, " $DECOMPOSED_NAME\n"),
            LookupItemRename(DECOMPOSED_NAME, COMPOSED_NAME),
        )

        // When
        val normalizedNames = renames.map { it.normalizedNewName }

        // Then
        assertEquals(List(2) { null }, normalizedNames)
    }
}
