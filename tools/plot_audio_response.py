"""Create a shareable coefficient-model figure; never label it as board data."""
import cmath
import hashlib
import json
import math
import re
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

root = Path(__file__).resolve().parent.parent
header = root / "src/firmware/fir_hw/fir_demo_data.h"
text = header.read_text().split("fir_demo_coeff[41] = {")[1].split("};")[0]
half = [int(s, 16) & 65535 for s in re.findall(r"0x[0-9A-Fa-f]+", text)]
assert half == [int(s, 16) for s in (root / "src/sim/vec_fir/coeff.hex").read_text().split()]
half = [s - 65536 if s >= 32768 else s for s in half]
coeff = half + half[::-1]
fs = 48000
frequencies = [fs * i / 8192 for i in range(4097)]
response = [abs(sum(c / 32768 * cmath.exp(-2j * math.pi * f / fs * n)
                    for n, c in enumerate(coeff))) for f in frequencies]
db = [max(-100, 20 * math.log10(max(x, 1e-15))) for x in response]
fig, ax = plt.subplots(figsize=(10.8, 5.4), layout="constrained")
fig.patch.set_facecolor("#f7f9fc")
ax.set_facecolor("white")
ax.plot([f/1000 for f in frequencies], db, color="#1763b0", linewidth=1.5)
for freq, color in [(1, "#21835b"), (12, "#b55e14")]:
    ax.axvline(freq, color=color, linestyle="--", linewidth=1)
ax.annotate("1 kHz test tone\nGain: +0.001 dB", xy=(1, 0), xytext=(3, -20),
            arrowprops={"arrowstyle":"->", "color":"#21835b"}, color="#146140")
ax.annotate("12 kHz test tone\nMathematical zero at nominal fs", xy=(12, -98), xytext=(13.4, -38),
            arrowprops={"arrowstyle":"->", "color":"#b55e14"}, color="#89430c")
ax.text(.98, .94, "82 taps / 41 unique Q15 coefficients\nLinear-phase delay: 40.5 samples (~0.844 ms)",
        ha="right", va="top", transform=ax.transAxes, fontsize=10,
        bbox={"boxstyle":"round,pad=0.5", "facecolor":"#eef3fa", "edgecolor":"none"})
ax.set(xlim=(0, 24), ylim=(-102, 4), xlabel="Frequency (kHz)", ylabel="Magnitude (dB)",
       title="Predicted FIR response and demonstration tones")
ax.grid(alpha=.18)
ax.spines[["top", "right"]].set_visible(False)
fig.supxlabel("Coefficient model only, fs = 48 kHz. Display floor: -100 dB. No analog or board measurement.",
              fontsize=9, color="#4c5868")
out = root / "logs/audio_demo_assets_1123"
out.mkdir(exist_ok=True)
paths=[]
for ext in ("png", "svg"):
    path = out / ("fir_response_model." + ext)
    fig.savefig(path, dpi=170, facecolor=fig.get_facecolor())
    paths.append(path)
plt.close(fig)
(out / "response_figure.json").write_text(json.dumps({
    "scope":"coefficient model only; not board or analog measurement",
    "sample_rate_Hz":fs,"plot_floor_dB":-100,
    "coefficient_header_sha256":hashlib.sha256(header.read_bytes()).hexdigest(),
    "files":{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
},indent=2)+"\n")
print("AUDIO RESPONSE FIGURE GENERATED: " + str(paths[0]))
