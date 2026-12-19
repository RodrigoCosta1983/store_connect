package com.storeeconnect.app

import kotlin.math.roundToInt

/** Geometry and volatile ESC/POS settings for the HML GoldenSky label path. */
internal object GoldenSkyEscPos {
    const val widthDots = 384
    const val normalRasterMode = 0

    fun scale(pageWidth: Int): Float = widthDots.toFloat() / pageWidth

    fun height(pageWidth: Int, pageHeight: Int): Int =
        (pageHeight * scale(pageWidth)).roundToInt()

    fun pageEnding(last: Boolean): ByteArray = if (last) 
        byteArrayOf(0x1D, 0x0C, 0x0A, 0x0A, 0x0A) else byteArrayOf(0x0A)

    fun startLabelJob(): ByteArray = byteArrayOf(
        0x1B, 0x40,             // ESC @ — initialize, as in the GoldenSky demo.
        0x1D, 0x4C, 0x00, 0x00, // GS L — left margin zero.
        0x1B, 0x61, 0x00        // ESC a — left justification.
    )
}
