"""Verify all 64KiB SRAM byte lanes against binary and the 128-bit init image."""
import argparse
import hashlib
import json
from pathlib import Path

from check_firmware_netlists import bank_content, read_ram


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ram_tsv", type=Path)
    parser.add_argument("binary", type=Path)
    parser.add_argument("mem128", type=Path)
    parser.add_argument("output_json", type=Path)
    args = parser.parse_args()
    binary = args.binary.read_bytes()
    assert 0 < len(binary) <= 65536, "Invalid firmware size"
    image = binary.ljust(65536, b"\0")
    rows = args.mem128.read_text().split()
    assert 0 < len(rows) <= 4096 and all(len(row) == 32 for row in rows), "Expected at most 4096x128 init rows"
    # axi_sram_ctrl explicitly initializes the whole memory to zero before
    # readmemh; firmware files legitimately contain only the populated rows.
    mem_image = b"".join(int(row, 16).to_bytes(16, "little") for row in rows).ljust(65536, b"\0")
    assert mem_image == image, "fw128.mem differs from binary/zero padding"
    banks = read_ram(args.ram_tsv)
    assert len(banks) == 16, "Expected all sixteen SRAM byte banks"
    candidates = {}
    for cell, props in banks.items():
        assert props["READ_WIDTH_B"] == "9" and props["WRITE_WIDTH_A"] == "9", "Unexpected SRAM bank organization"
        content, known = bank_content(props)
        assert known == b"\xff" * 4096, "SRAM INIT contains unknown bytes"
        candidates[cell] = [lane for lane in range(16) if content == image[lane::16]]
        assert candidates[cell], "Bank does not match firmware: " + cell
    # Byte-identical lanes may be ambiguous, but all sixteen lanes must still
    # admit a complete one-to-one assignment over the FULL zero-padded image.
    owner = {}

    def assign(cell, seen):
        for lane in candidates[cell]:
            if lane in seen:
                continue
            seen.add(lane)
            if lane not in owner or assign(owner[lane], seen):
                owner[lane] = cell
                return True
        return False

    for cell in sorted(banks, key=lambda c: len(candidates[c])):
        assert assign(cell, set()), "Incomplete SRAM byte-lane mapping"
    result = {"init_component_pass": True, "global_signoff": False,
              "firmware_bytes": len(binary), "verified_sram_bytes": 65536,
              "lane_to_cell": {str(lane): cell for lane, cell in sorted(owner.items())},
              "input_sha256": {str(p.resolve()): sha(p) for p in [args.ram_tsv, args.binary, args.mem128]}}
    args.output_json.write_text(json.dumps(result, indent=2) + "\n")
    print("SRAM INIT COMPONENT PASS: 16 banks, 65536 exact bytes, binary and fw128.mem agree")


if __name__ == "__main__":
    main()
