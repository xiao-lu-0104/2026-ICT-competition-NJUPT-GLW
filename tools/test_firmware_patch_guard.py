"""Check that real exported firmware/netlist data is rejected after corruption."""
import json
import re
import subprocess
import sys
from pathlib import Path


def main():
    root = Path(__file__).resolve().parents[1]
    data = root / "logs/board128_build_native504_patch"
    out = root / "logs/firmware_patch_guard_tests"
    out.mkdir(parents=True, exist_ok=True)
    arguments = [data / "old_zero.v", data / "new_zero.v", data / "old_ram.tsv",
                 data / "new_ram.tsv", root / "src/firmware/fw.bin",
                 root / "logs/firmware_native504/fw.bin", out / "audit.json"]

    def rejected(label, args, reason, extra=()):
        result = subprocess.run([sys.executable, str(root / "tools/check_firmware_netlists.py"),
                                 *map(str, args), *map(str, extra)], capture_output=True, text=True)
        if result.returncode == 0 or reason not in result.stderr:
            raise AssertionError(f"Guard did not reject {label} for the expected reason")
        print(f"PASS reject {label}")

    verilog = arguments[1].read_text(encoding="utf-8")
    pattern = re.compile(r"(\.INIT\(\d+'h)([0-9A-Fa-f]+)(\))")
    changed, count = pattern.subn(lambda m: m[1] + f"{int(m[2], 16)^1:0{len(m[2])}X}" + m[3], verilog, count=1)
    if count != 1:
        raise AssertionError("No LUT INIT found for mutation")
    mutated = out / "changed_logic.v"
    mutated.write_text(changed, encoding="utf-8")
    args = list(arguments); args[1] = mutated
    rejected("one LUT INIT bit change", args, "Hardware netlists differ")

    rows = arguments[3].read_text(encoding="utf-8").splitlines()
    for index, row in enumerate(rows):
        cell, prop, value = row.split("\t")
        if prop == "INIT_00":
            width, digits = value.lower().split("'h")
            rows[index] = f"{cell}\t{prop}\t{width}'h{int(digits,16)^1:064X}"
            break
    else:
        raise AssertionError("No SRAM INIT_00 found")
    mutated = out / "changed_firmware.tsv"
    mutated.write_text("\n".join(rows)+"\n", encoding="utf-8")
    args = list(arguments); args[3] = mutated
    rejected("one firmware bit change", args, "Cannot reconstruct")

    mutated = out / "changed_readback.tsv"
    mutated.write_text(arguments[3].read_text(encoding="utf-8").replace("\tREAD_WIDTH_B\t9", "\tREAD_WIDTH_B\t18", 1), encoding="utf-8")
    rejected("routed BRAM configuration change", arguments, "Routed checkpoint RAM readback differs",
             ("--patched-ram", mutated))

    mutated = out / "changed_manifest.json"
    mutated.write_text(json.dumps({"inputs": [{"path": str(root / "src/axi/dma6.v"),
                                              "sha256": "0"*64}]}), encoding="utf-8")
    rejected("changed hardware source fingerprint", arguments, "Hardware source/constraints changed",
             ("--hardware-manifest", mutated))
    print("FIRMWARE PATCH GUARD ALL PASS: 4 rejection cases")


if __name__ == "__main__":
    main()
