package com.xpunge.rn

internal object XpungeKeyMaterial {

    internal val partA: ByteArray = byteArrayOf(
        0xDB.toByte(), 0x06, 0xCE.toByte(), 0xFA.toByte(), 0x2D, 0x66, 0xAD.toByte(), 0x16,
    )

    internal val partD: ByteArray = byteArrayOf(
        0xDC.toByte(), 0x6B, 0x42, 0x25, 0x5D, 0x3A, 0x2A, 0x5C,
    )
}
