"""Exhaustively check the aligned, non-crossing AXI page-sizing identity.

An arithmetic proof only; run the wide DMA RTL regressions separately.
"""
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
count = 0
for size in (2, 3, 4):
    page_beats = 4096 >> size
    for offset in range(0, 4096, 1 << size):
        left = (4096 - offset) >> size
        # Include idle's zero count as well as every legal burst length.
        for beats in range(0, min(256, left) + 1):
            byte_sum = (offset + (beats << size)) & 4095
            old = (4096 - byte_sum) >> size
            after = left - beats
            new = page_beats if after == 0 else after
            assert old == new, (size, offset, beats, old, new)
            count += 1
result = {"arithmetic_identity_pass": True, "cases": count,
          "assumptions": ["AXI transfer sizes 4/8/16 bytes", "address aligned to transfer size",
                          "current burst 0..256 beats", "current burst never crosses 4KiB"],
          "scope": "boundary-beat identity; RTL, timing and full-system tests are separate",
          "source_sha256": {str(p): hashlib.sha256((root / p).read_bytes()).hexdigest()
                            for p in [Path("src/axi/dma6.v"), Path("src/audio/dma6_audio.v"),
                                      Path("tools/make_audio_variants.py")]}}
out = root / "logs/audio_soc_work_1123/dma_boundary_identity_v5.json"
out.write_text(json.dumps(result, indent=2) + "\n")
print(f"DMA BOUNDARY ARITHMETIC IDENTITY PASS: {count} aligned non-crossing cases; RTL validation separate")
