"""Encode a verified 16-lane SRAM map into RAMB36 INIT properties."""
import argparse
import json
from pathlib import Path


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("old_audit")
    parser.add_argument("binary")
    parser.add_argument("output_tcl")
    args=parser.parse_args()
    audit=json.loads(Path(args.old_audit).read_text(encoding="utf-8-sig"))
    if not audit.get("init_component_pass"):
        raise ValueError("Existing byte-lane mapping was not verified")
    mapping=audit["lane_to_cell"]
    if set(mapping)!=set(map(str,range(16))) or len(set(mapping.values()))!=16:
        raise ValueError("Expected a complete one-to-one mapping of all 16 lanes")
    binary=Path(args.binary).read_bytes()
    if not 0<len(binary)<=12288:
        raise ValueError("Firmware must fit below the 0x3000 print buffer")
    image=binary.ljust(65536,b"\0")
    lines=[]
    for lane,cell in sorted(mapping.items(),key=lambda item:int(item[0])):
        if any(c in cell for c in "{}\r\n"):
            raise ValueError("Unexpected cell-name escaping")
        bank=image[int(lane)::16]
        lines.append(f"set target [get_cells {{{cell}}}]")
        lines.append('if {[llength $target] != 1} {error "Missing SRAM bank"}')
        for index in range(128):
            value=int.from_bytes(bank[32*index:32*(index+1)],"little")
            lines.append(f"set_property INIT_{index:02X} 256'h{value:064x} $target")
        for index in range(16):
            lines.append(f"set_property INITP_{index:02X} 256'h0 $target")
    Path(args.output_tcl).write_text("\n".join(lines)+"\n",encoding="utf-8")


if __name__=="__main__":
    main()
