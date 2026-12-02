"""Load 82 MATLAB Q1.15 coefficients into the general-mode candidate firmware.

MATLAB: h=fir1(81,2000/(48000/2),'low',blackman(82));
        q=max(-32768,min(32767,round(h*32768))); writematrix(q(:),'coeff_q15.csv');
Usage: python tools/load_fir_coefficients.py coeff_q15.csv --port COM12
The candidate serial.bit must support the COEFF82 protocol (old images do not).
"""
import argparse
import binascii
import re
import struct
import time
from pathlib import Path


def read_coefficients(path):
    tokens = re.split(r"[,;\s]+", Path(path).read_text(encoding="utf-8-sig").strip())
    numbers = [float(token) for token in tokens if token]
    if len(numbers) != 82:
        raise ValueError(f"Expected 82 independent coefficients, received {len(numbers)}")
    if any(not v.is_integer() or not -32768 <= v <= 32767 for v in numbers):
        raise ValueError("Provide integer Q1.15 coefficients in [-32768,32767]")
    return [int(v) for v in numbers]


def await_line(port, expected, timeout=15):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        line = port.readline().decode("ascii", errors="replace").strip()
        if line:
            print(line, flush=True)
        if line.startswith("COEFF82 ABORT") or line.startswith("COEFF82 FAIL") or line == "COEFF82 BUSY":
            raise RuntimeError(line)
        if line.startswith(expected):
            return line
    raise TimeoutError(f"Expected {expected!r}. Confirm candidate firmware and free UART port.")


def upload(port, coefficients):
    port.reset_input_buffer()
    port.write(b"c")
    await_line(port, "COEFF82 READY")
    for index, value in enumerate(coefficients):
        port.write(f"{value & 65535:04X}\n".encode("ascii"))
        line = await_line(port, f"COEFF82 ACK {index}")
        if line != f"COEFF82 ACK {index}":
            raise RuntimeError(f"Coefficient acknowledgement out of order: {line}")
    crc = binascii.crc32(struct.pack("<82h", *coefficients))
    port.write(f"{crc:08X}\n".encode("ascii"))
    return await_line(port, "COEFF82 PASS", timeout=30)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("coefficients")
    parser.add_argument("--port", required=True)
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--capture-wave", help="After loading, run w and save its input/output CSV")
    args = parser.parse_args()
    coefficients = read_coefficients(args.coefficients)
    import serial
    with serial.Serial(args.port, args.baud, timeout=0.25, write_timeout=3) as port:
        upload(port, coefficients)
        if args.capture_wave:
            port.write(b"w")
            rows = []
            deadline = time.monotonic()+30
            while time.monotonic()<deadline:
                line=port.readline().decode("ascii",errors="replace").strip()
                if line:
                    print(line, flush=True)
                if "FAIL" in line:
                    raise RuntimeError(line)
                if re.fullmatch(r"-?\d+,-?\d+",line):
                    rows.append(line)
                if line=="WAVE DONE":
                    break
            if len(rows)!=256:
                raise RuntimeError(f"Expected 256 input/output rows, got {len(rows)}")
            path=Path(args.capture_wave)
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text("input,output\n"+"\n".join(rows)+"\n",encoding="utf-8")


if __name__ == "__main__":
    main()
