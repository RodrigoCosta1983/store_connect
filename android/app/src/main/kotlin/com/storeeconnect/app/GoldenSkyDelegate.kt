package com.storeeconnect.app
interface GoldenSkyDelegate {
    fun permissionsResult(requestCode: Int)
    fun close()
}