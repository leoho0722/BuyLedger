package com.leoho.buyledger.ui.designsystem

import kotlin.test.Test
import kotlin.test.assertEquals

/** 名稱與值並排時的寬度分配 */
class LabelWidthTest {

    /** 驗證兩者都放得下時，值保留原本的寬度，其餘給名稱 */
    @Test
    fun labelWidth_兩者放得下_都不換行() {
        assertEquals(120, labelWidth(available = 300, label = 60, value = 180))
    }

    /** 驗證值太長時，不到一半的名稱保留原本的寬度，由值換行 */
    @Test
    fun labelWidth_值太長_名稱不換行() {
        assertEquals(60, labelWidth(available = 300, label = 60, value = 400))
    }

    /** 驗證名稱太長時，不到一半的值保留原本的寬度，由名稱換行 */
    @Test
    fun labelWidth_名稱太長_值不換行() {
        assertEquals(220, labelWidth(available = 300, label = 400, value = 80))
    }

    /** 驗證兩者都超過一半時各佔一半，任何一邊都不會擠到看不見 */
    @Test
    fun labelWidth_兩者都太長_各佔一半() {
        assertEquals(150, labelWidth(available = 300, label = 400, value = 500))
    }

    /** 驗證沒有寬度可以分配時不會得到負的寬度 */
    @Test
    fun labelWidth_沒有寬度_都是零() {
        assertEquals(0, labelWidth(available = 0, label = 60, value = 80))
    }
}
