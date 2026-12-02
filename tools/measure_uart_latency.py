"""Measure the official PC simulated-sensor -> corresponding UART result path.

Requires the general-mode candidate firmware. The t command configures and
warms the FIR before READY; coefficient setup is outside the timed window.
Reported time includes host/USB/UART input and output, packing and DMA.
It must not be compared as if it were a core-only or GPIO response latency.
"""
import argparse
import json
import statistics
import struct
import time
from datetime import datetime
from pathlib import Path


def reference(samples):
    return [max(-32768, min(32767, round((16384*x-(8192*samples[i-1] if i else 0))/32768)))
            for i, x in enumerate(samples)]


def read_exact(port, size):
    result = bytearray()
    while len(result) < size:
        part = port.read(size-len(result))
        if not part:
            raise TimeoutError(f"UART result truncated: {len(result)}/{size} bytes")
        result.extend(part)
    return bytes(result)


def measure(port, samples):
    port.reset_input_buffer()
    port.write(b"t")
    for _ in range(50):
        line = port.readline()
        if b"LATENCY ABORT" in line:
            raise RuntimeError(line.decode(errors="replace"))
        if line.startswith(b"LATENCY READY N=4"):
            break
    else:
        raise TimeoutError("No LATENCY READY from candidate firmware")
    payload = struct.pack("<4h", *samples)
    start = time.perf_counter_ns()
    if port.write(payload) != len(payload):
        raise RuntimeError("Partial UART input write")
    first = read_exact(port, 2)
    first_time = time.perf_counter_ns()
    remaining = read_exact(port, 6)
    all_time = time.perf_counter_ns()
    actual = list(struct.unpack("<4h", first+remaining))
    wanted = reference(samples)
    if actual != wanted:
        raise RuntimeError(f"Unmatched results: got {actual}, expected {wanted}")
    return {"input": samples, "output": actual,
            "first_matching_output_us": (first_time-start)/1000,
            "all_four_outputs_us": (all_time-start)/1000}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", required=True)
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--runs", type=int, default=10)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    if not 1 <= args.runs <= 100:
        parser.error("runs must be in [1,100]")
    import serial
    runs = []
    with serial.Serial(args.port, args.baud, timeout=1, write_timeout=3) as port:
        for index in range(args.runs):
            result = measure(port, [12345-index, -23456+index, 30000, -10000])
            runs.append(result)
            print(json.dumps(result), flush=True)
            time.sleep(0.05)
    report = {"captured_at": datetime.now().astimezone().isoformat(), "port": args.port,
              "baud": args.baud, "path": "PC simulated sensor -> UART -> DMA/FIR -> UART -> PC",
              "start_event": "perf_counter_ns immediately before first input write",
              "end_event": "perf_counter_ns after receiving both bytes of matching output[0]",
              "preconfigured": True, "samples_per_transaction": 4, "runs": runs,
              "median_us": statistics.median(r["first_matching_output_us"] for r in runs),
              "min_us": min(r["first_matching_output_us"] for r in runs),
              "max_us": max(r["first_matching_output_us"] for r in runs)}
    Path(args.output).parent.mkdir(parents=True, exist_ok=True)
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
