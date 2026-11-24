"""Freeze actual audio-build inputs and validate its production firmware."""
import hashlib
import json
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
out, mem = (Path(p).resolve() for p in sys.argv[1:3])
meta = json.loads((mem.parent / "build.json").read_text(encoding="utf-8-sig"))
if (meta["cpu_hz"] != 71724138 or not meta.get("audio_candidate") or
        meta.get("audio_selftest") or meta["sim_print_only"] or meta["scheduler_demo"]):
    raise SystemExit("Wrong firmware profile for audio board candidate")
for item in meta["sources"]:
    if hashlib.sha256(Path(item["path"]).read_bytes()).hexdigest().lower() != item["sha256"].lower():
        raise SystemExit("Firmware input changed after compilation: " + item["path"])
binary = mem.parent / "fw.bin"
if hashlib.sha256(binary.read_bytes()).hexdigest().lower() != meta["binary_sha256"].lower():
    raise SystemExit("Firmware binary changed")
rows = mem.read_text().splitlines()
if not rows or len(rows) > 4096 or any(not re.fullmatch(r"[0-9a-fA-F]{32}", r) for r in rows):
    raise SystemExit("Invalid 128-bit firmware image")
mem_image = b"".join(int(r, 16).to_bytes(16, "little") for r in rows).ljust(65536, b"\0")
if mem_image != binary.read_bytes().ljust(65536, b"\0"):
    raise SystemExit("128-bit firmware image differs from binary/zero padding")
script = root / "tools/build_audio_soc.tcl"
paths = [root / p for p in re.findall(r"src/[A-Za-z0-9_/.-]+\.v", script.read_text())]
paths += list((root / "src/fir").glob("*.v"))
paths += [root / p for p in ["constraints/audio_soc_base.xdc",
    "constraints/audio_wukong_v1_master_pins.xdc", "constraints/audio_soc_timing.tcl",
    "constraints/axi_fifo_gray.tcl", "tools/build_audio_soc.tcl", "tools/capture_audio_sources.py",
    "tools/check_bram_reset.tcl", "tools/make_audio_variants.py", "src/audio/main_audio.c",
    "src/audio/audio_control.inc"]]
paths += [mem, binary, mem.parent / "build.json"]
manifest = {"profile": "isolated audio candidate CPU71.724/data130; shared quad FIR; scheduler disabled",
    "not_released": True, "inputs": [{"path": str(p), "sha256": hashlib.sha256(p.read_bytes()).hexdigest()}
        for p in dict.fromkeys(paths)]}
(out / "source_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
print("AUDIO SOURCE/FIRMWARE PREFLIGHT PASS:", len(manifest["inputs"]), "inputs")
