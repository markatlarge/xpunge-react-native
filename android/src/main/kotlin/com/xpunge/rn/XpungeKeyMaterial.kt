package com.xpunge.rn

internal object XpungeKeyMaterial {

    internal val partA: ByteArray = byteArrayOf(
        0x86.toByte(), 0x4B, 0x10, 0x6F, 0x90.toByte(), 0x88.toByte(), 0x32, 0x79,
    )

    internal val partD: ByteArray = byteArrayOf(
        0xE4.toByte(), 0x7C, 0xE5.toByte(), 0x65, 0xBD.toByte(), 0x80.toByte(), 0xFA.toByte(), 0xA7.toByte(),
    )
}
