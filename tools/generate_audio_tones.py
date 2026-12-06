"""Generate low-volume stereo 1 kHz and 4 kHz WAV files for the audio demo."""
import math
import struct
import wave
from pathlib import Path

output = Path(__file__).resolve().parent.parent / 'logs' / 'audio_tones'
output.mkdir(parents=True, exist_ok=True)
fs, duration = 48000, 15
for frequency in (1000, 4000):
    destination = output / f'tone_{frequency}Hz.wav'
    with wave.open(str(destination), 'wb') as stream:
        stream.setnchannels(2)
        stream.setsampwidth(2)
        stream.setframerate(fs)
        frames = bytearray()
        for n in range(fs * duration):
            fade = min(1.0, n / (0.01 * fs), (fs * duration - 1 - n) / (0.01 * fs))
            sample = round(0.12 * 32767 * fade * math.sin(2 * math.pi * frequency * n / fs))
            frames.extend(struct.pack('<hh', sample, sample))
        stream.writeframes(frames)
    print(destination)
