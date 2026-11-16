"""Gate a firmware-only BRAM update against two synthesized hardware netlists."""
import argparse
import hashlib
import json
import re
from pathlib import Path


def normalized_netlist(path):
    text = Path(path).read_text(encoding="utf-8")
    # Post-synthesis attributes and comments are metadata. Keep every module,
    # primitive parameter and connection; SRAM INIT values were zeroed in Tcl.
    text = re.sub(r"\(\*.*?\*\)", "", text, flags=re.S)
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    # Retain token boundaries, escaped identifiers and quoted string contents.
    # Removing whitespace by concatenation could otherwise hide an identifier
    # boundary change in a netlist containing escaped Verilog names.
    tokens = re.findall(r'"(?:\\.|[^"\\])*"|\\[^\s]+|[A-Za-z_$][\w$]*|[0-9]+|[^\s]', text)
    return json.dumps(tokens, separators=(",", ":"))


def read_ram(path):
    cells = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        cell, prop, value = line.split("\t")
        cells.setdefault(cell, {})[prop] = value.upper()
    return cells


def memory_property(prop):
    return bool(re.fullmatch(r"INIT(?:P)?_[0-9A-F]{2}", prop))


def bank_content(props):
    data, known = bytearray(), bytearray()
    for index in range(128):
        value = props[f"INIT_{index:02X}"]
        digits = value.split("'H", 1)[-1].replace("_", "").rjust(64, "0")
        if len(digits) != 64 or re.search(r"[^0-9A-FXZ?]", digits):
            raise ValueError(f"Unsupported INIT encoding: {value}")
        data.extend(int(re.sub(r"[XZ?]", "0", digits), 16).to_bytes(32, "little"))
        known.extend(int("".join("0" if c in "XZ?" else "F" for c in digits), 16).to_bytes(32, "little"))
    return bytes(data), bytes(known)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("old_netlist", type=Path)
    parser.add_argument("new_netlist", type=Path)
    parser.add_argument("old_ram", type=Path)
    parser.add_argument("new_ram", type=Path)
    parser.add_argument("old_bin", type=Path)
    parser.add_argument("new_bin", type=Path)
    parser.add_argument("audit", type=Path)
    parser.add_argument("--patched-ram", type=Path)
    parser.add_argument("--hardware-manifest", type=Path)
    args = parser.parse_args()
    hardware_inputs_checked = 0
    if args.hardware_manifest:
        manifest = json.loads(args.hardware_manifest.read_text(encoding="utf-8-sig"))
        for entry in manifest["inputs"]:
            path = Path(entry["path"])
            if path.suffix.lower() in (".v", ".xdc"):
                actual = hashlib.sha256(path.read_bytes()).hexdigest()
                if actual.lower() != entry["sha256"].lower():
                    raise ValueError(f"Hardware source/constraints changed: {path}")
                hardware_inputs_checked += 1
        if hardware_inputs_checked == 0:
            raise ValueError("No hardware inputs in reference manifest")
    old_logic = normalized_netlist(args.old_netlist)
    new_logic = normalized_netlist(args.new_netlist)
    if old_logic != new_logic:
        raise ValueError("Hardware netlists differ beyond SRAM initialization; full implementation required")
    old, new = read_ram(args.old_ram), read_ram(args.new_ram)
    if len(old) != 16 or old.keys() != new.keys():
        raise ValueError("Expected the same 16 SRAM RAMB36 banks")
    old_bin, new_bin = args.old_bin.read_bytes(), args.new_bin.read_bytes()
    if max(len(old_bin), len(new_bin)) > 8192:
        raise ValueError("Firmware exceeds the 0x2000 print-buffer boundary")
    images = [data + bytes((-len(data)) % 16) for data in (old_bin, new_bin)]
    candidates = {}
    for cell in old:
        for prop in old[cell].keys() | new[cell].keys():
            if not memory_property(prop) and old[cell].get(prop) != new[cell].get(prop):
                raise ValueError(f"RAM configuration changed: {cell} {prop}")
        if new[cell]["WRITE_WIDTH_A"] != "9" or new[cell]["READ_WIDTH_B"] != "9":
            raise ValueError("Only the verified 4096x8-byte-bank organization is supported")
        contents = [bank_content(ram[cell]) for ram in (old, new)]
        candidates[cell] = []
        for lane in range(16):
            matches = True
            for image, (content, known) in zip(images, contents):
                expected = image[lane::16]
                matches &= (known[:len(expected)] == b"\xff" * len(expected)
                            and content[:len(expected)] == expected)
            if matches:
                candidates[cell].append(lane)
        if not candidates[cell]:
            raise ValueError(f"Cannot reconstruct the old AND new firmware in {cell}")
    # Identical byte lanes may have multiple candidates. Require a complete
    # one-to-one mapping; any ambiguity then represents identical image bytes.
    owners = {}
    def assign(cell, visited):
        for lane in candidates[cell]:
            if lane in visited:
                continue
            visited.add(lane)
            if lane not in owners or assign(owners[lane], visited):
                owners[lane] = cell
                return True
        return False
    for cell in sorted(old, key=lambda key: len(candidates[key])):
        if not assign(cell, set()):
            raise ValueError("SRAM byte lanes do not form a complete mapping")
    if args.patched_ram and read_ram(args.patched_ram) != new:
        raise ValueError("Routed checkpoint RAM readback differs from new synthesis")
    result = {
        "hardware_logic_equal": True,
        "hardware_input_hashes_checked": hardware_inputs_checked,
        "normalized_logic_sha256": hashlib.sha256(old_logic.encode()).hexdigest(),
        "old_firmware_sha256": hashlib.sha256(old_bin).hexdigest(),
        "new_firmware_sha256": hashlib.sha256(new_bin).hexdigest(),
        "new_firmware_bytes": len(new_bin),
        "ram_count": len(old),
        "byte_lanes": {str(lane): cell for lane, cell in sorted(owners.items())},
        "routed_ram_readback_checked": bool(args.patched_ram),
    }
    args.audit.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print("FIRMWARE NETLIST CHECK PASS: identical logic; 16 byte banks reconstructed"
          + ("; routed INIT readback verified" if args.patched_ram else ""))


if __name__ == "__main__":
    main()
