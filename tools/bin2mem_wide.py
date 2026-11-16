"""Convert a raw little-endian firmware binary to 32/64/128-bit readmemh rows."""
import argparse
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--width", type=int, choices=(32, 64, 128), default=128)
    args = parser.parse_args()
    data = args.input.read_bytes()
    stride = args.width // 8
    data += bytes((-len(data)) % stride)
    rows = (f"{int.from_bytes(data[i:i+stride], 'little'):0{stride*2}x}\n"
            for i in range(0, len(data), stride))
    args.output.write_text("".join(rows), encoding="ascii")
    print(f"wrote {len(data)//stride} x {args.width}-bit words: {args.output}")


if __name__ == "__main__":
    main()
