"""Write a 128-byte EDID 1.4 for a virtual 3840x2160@60 monitor to stdout."""

import sys


def detailed_timing(clock_khz, hact, hfp, hsync, hblank, vact, vfp, vsync, vblank, hmm, vmm):
    return bytes([
        *(clock_khz // 10).to_bytes(2, "little"),
        hact & 0xFF, hblank & 0xFF, (hact >> 8) << 4 | hblank >> 8,
        vact & 0xFF, vblank & 0xFF, (vact >> 8) << 4 | vblank >> 8,
        hfp & 0xFF, hsync & 0xFF, (vfp & 0xF) << 4 | vsync & 0xF,
        (hfp >> 8) << 6 | (hsync >> 8) << 4 | (vfp >> 4) << 2 | vsync >> 4,
        hmm & 0xFF, vmm & 0xFF, (hmm >> 8) << 4 | vmm >> 8,
        0, 0,
        0x1A,  # digital separate sync, +hsync -vsync
    ])


def text(tag, value):
    return bytes([0, 0, 0, tag, 0]) + (value + "\n").encode().ljust(13, b" ")[:13]


letters = [ord(c) - 64 for c in "NEA"]
edid = b"".join([
    bytes.fromhex("00ffffffffffff00"),
    (letters[0] << 10 | letters[1] << 5 | letters[2]).to_bytes(2, "big"),
    (1).to_bytes(2, "little"),  # product
    (1).to_bytes(4, "little"),  # serial
    bytes([1, 36, 1, 4]),  # week 1 of 2026, EDID 1.4
    bytes([0xA5, 60, 34, 120, 0x06]),  # 8-bit DisplayPort, 60x34 cm, gamma 2.2, sRGB, preferred timing
    bytes.fromhex("ee91a3544c99260f5054"),  # sRGB primaries
    bytes(3),  # no established timings
    b"\x01\x01" * 8,  # no standard timings
    # CVT reduced blanking, 533.25 MHz
    detailed_timing(533250, 3840, 48, 32, 160, 2160, 3, 5, 62, 600, 340),
    text(0xFC, "Virtual 4K"),
    text(0xFF, "1"),
    bytes([0, 0, 0, 0xFD, 0, 24, 75, 30, 140, 60, 0x01]) + b"\x0a" + b" " * 6,
    bytes([0]),  # no extensions
])
sys.stdout.buffer.write(edid + bytes([-sum(edid) & 0xFF]))
