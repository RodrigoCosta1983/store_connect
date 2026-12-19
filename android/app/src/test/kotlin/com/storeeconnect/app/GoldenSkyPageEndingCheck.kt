package com.storeeconnect.app

fun main() {
    fun endings(count: Int) = (0 until count).map { GoldenSkyEscPos.pageEnding(it == count - 1).map { b -> b.toInt() and 255 } }
    val lf = listOf(0x0A)
    val final = listOf(0x1D, 0x0C, 0x0A, 0x0A, 0x0A)
    check(endings(1) == listOf(final))
    check(endings(2) == listOf(lf, final))
    check(endings(3) == listOf(lf, lf, final))
    println("Finalizacoes 1/2/3 etiquetas: PASS")
}