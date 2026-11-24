"""Deterministic original test tones for the ADC/FIR/DAC demonstration."""
import cmath
import hashlib
import json
import math
import re
import struct
import wave
from pathlib import Path

root = Path(__file__).resolve().parent.parent
out = root / "logs/audio_demo_assets_1123"
out.mkdir(parents=True, exist_ok=True)
fs, duration, amplitude = 48000, 5, 4800
header = root / "src/firmware/fir_hw/fir_demo_data.h"
part = header.read_text().split("fir_demo_coeff[41] = {")[1].split("};")[0]
coeff = [int(x, 16) & 65535 for x in re.findall(r"0x[0-9A-Fa-f]+", part)]
expected = [int(s, 16) for s in (root / "src/sim/vec_fir/coeff.hex").read_text().split()]
if coeff != expected:
    raise SystemExit("Firmware and test coefficient sets differ")
half = [x - 65536 if x >= 32768 else x for x in coeff]
full = half + half[::-1]
response = {}
for freq in [1000, 4000, 7200, 12000]:
    h = sum(c / 32768 * cmath.exp(-2j * math.pi * freq / fs * n) for n, c in enumerate(full))
    theoretical_zero = abs(h) < 1e-10
    response[str(freq)] = {"gain": abs(h),
                           "dB": None if theoretical_zero else 20 * math.log10(abs(h)),
                           "theoretical_zero": theoretical_zero}
files = []
for name, tones in [("01_1kHz.wav", [1000]), ("02_12kHz.wav", [12000]),
                    ("03_1k_plus_12kHz.wav", [1000, 12000])]:
    frames = bytearray()
    peak = 0
    for n in range(fs * duration):
        envelope = min(1.0, n / (fs * 0.01), (fs * duration - 1 - n) / (fs * 0.01))
        value = round(envelope * amplitude * sum(math.sin(2 * math.pi * f * n / fs) for f in tones))
        peak = max(peak, abs(value))
        frames.extend(struct.pack("<hh", value, value))
    path = out / name
    with wave.open(str(path), "wb") as f:
        f.setnchannels(2); f.setsampwidth(2); f.setframerate(fs); f.writeframes(frames)
    files.append({"file": name, "tones_Hz": tones, "peak_PCM16": peak,
                  "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
result = {"scope": "original PCM test assets and coefficient-only response, not analog measurement",
          "zero_response_note": "Structural zero is a mathematical prediction at nominal fs; numerical residue is not measurable attenuation. Actual clocks, quantization and analog noise limit rejection.",
          "sample_rate_Hz": fs, "duration_s": duration, "channels": 2, "bits": 16,
          "amplitude_per_tone_PCM16": amplitude, "fade_ms": 10,
          "coefficient_header_sha256": hashlib.sha256(header.read_bytes()).hexdigest(),
          "firmware_coeffs_match_vectors": True, "coefficient_response": response,
          "FIR_linear_phase_group_delay_samples": 40.5,
          "FIR_group_delay_ms_at_nominal_audio_fs": 40.5 / (725e6 / 59 / 256) * 1000,
          "files": files}
(out / "manifest.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
print(json.dumps(result, indent=2))
