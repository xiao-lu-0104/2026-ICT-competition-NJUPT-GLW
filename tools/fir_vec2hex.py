#!/usr/bin/env python3
"""Extract fir_demo vectors from src/firmware/fir_hw/fir_demo_data.h into
$readmemh hex files for src/sim/tb_fir_vec.v (low 16 bits, 4 hex digits)."""

import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src", "firmware", "fir_hw", "fir_demo_data.h")
OUTDIR = os.path.join(ROOT, "src", "sim", "vec_fir")


def grab(text, name):
    m = re.search(r"uint32_t %s\[\d+\]\s*=\s*\{(.*?)\};" % name, text, re.S)
    vals = re.findall(r"0x([0-9A-Fa-f]{8})", m.group(1))
    return [v[-4:].upper() for v in vals]


def main():
    with open(SRC, encoding="ascii") as f:
        text = f.read()
    os.makedirs(OUTDIR, exist_ok=True)
    for name, out in (("fir_demo_coeff", "coeff.hex"),
                      ("fir_demo_input", "input.hex"),
                      ("fir_demo_expect", "expect.hex")):
        vals = grab(text, name)
        path = os.path.join(OUTDIR, out)
        with open(path, "w", newline="\n") as f:
            f.write("\n".join(vals) + "\n")
        print("wrote %s (%d values)" % (path, len(vals)))


if __name__ == "__main__":
    main()
