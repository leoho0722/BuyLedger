package com.leoho.buyledger.shared.capabilities

/** 照片存進帳本之前的正規化規格，兩個平台使用同一組數值 */
public object PhotoNormalizationSpec {

    /** 正規化後最長邊的像素上限 */
    public val maxPixelSize: Int = 1_600

    /** JPEG 壓縮品質，0 到 1，1 是最高品質 */
    public val jpegQuality: Double = 0.75
}
