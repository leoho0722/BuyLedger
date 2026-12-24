package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.interopprobe.CoroutineProbe
import com.leoho.buyledger.shared.interopprobe.LifetimeProbe
import com.leoho.buyledger.shared.interopprobe.PlatformProbe
import com.leoho.buyledger.shared.interopprobe.ValueProbe

/**
 * 建立驗證例外、取消與串流的物件
 *
 * @return 新的 [CoroutineProbe]
 */
public fun makeCoroutineProbe(): CoroutineProbe = CoroutineProbe()

/**
 * 建立驗證 Swift 實作 Kotlin 介面的物件
 *
 * @return 新的 [PlatformProbe]
 */
public fun makePlatformProbe(): PlatformProbe = PlatformProbe()

/**
 * 建立驗證物件釋放的物件
 *
 * @return 新的 [LifetimeProbe]
 */
public fun makeLifetimeProbe(): LifetimeProbe = LifetimeProbe()

/**
 * 建立驗證型別對應與資料傳遞的物件
 *
 * @return 新的 [ValueProbe]
 */
public fun makeValueProbe(): ValueProbe = ValueProbe()
