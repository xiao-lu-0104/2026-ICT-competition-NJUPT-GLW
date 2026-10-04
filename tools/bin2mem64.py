#!/usr/bin/env python3
"""bin2mem64.py <in.bin> <out.mem>

Convert a raw firmware binary into a 64-bit-wide $readmemh image
(one 16-hex-digit line per 64-bit word, little-endian byte order),
matching axi_sram_ctrl with P_DW=64. An odd trailing 32-bit word is
zero-padded to a full 64-bit line.
"""
import sys


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 1
    with open(sys.argv[1], "rb") as f:
        data = f.read()
    if len(data) % 4:
        print("warning: binary size is not a multiple of 4 bytes; padding", file=sys.stderr)
    if len(data) % 8:
        data += b"\x00" * (8 - len(data) % 8)
    with open(sys.argv[2], "w") as f:
        for i in range(0, len(data), 8):
            lo = int.from_bytes(data[i:i + 4], "little")
            hi = int.from_bytes(data[i + 4:i + 8], "little")
            f.write(f"{hi:08x}{lo:08x}\n")
    print(f"wrote {len(data)//8} x 64-bit words to {sys.argv[2]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
