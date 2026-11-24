"""Check the private routed audio audit, including ADC oversampling margin.

This is one component of signoff. It never turns a failed global STA into PASS
and never generates a bitstream. Delays include an assumed 20pF output load.
"""
import argparse
import csv
import hashlib
import json
import re
from pathlib import Path


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def field(text, label):
    pattern = r"\s+".join(re.escape(word) for word in label.split())
    match = re.search(pattern + r"\s*:\s*([-+\d.]+)ns", text)
    if not match:
        raise ValueError("Missing timing field: " + label)
    return float(match[1])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("audit_directory", type=Path)
    args = parser.parse_args()
    out = args.audit_directory.resolve()
    if not (out / "audit_complete.txt").is_file():
        raise SystemExit("Audit did not finish")
    provenance = list(csv.DictReader((out / "provenance.tsv").open(), delimiter="\t"))
    assert {p["input"] for p in provenance} == {"checkpoint", "audit_script"}
    for p in provenance:
        assert sha(Path(p["path"])) == p["sha256"], "Audit input changed: " + p["path"]
    serial = {r["path"]: r for r in csv.DictReader((out / "serial_routes.tsv").open(), delimiter="\t")}
    assert set(serial) == {"bclk_clock_to_pin", "adc_port_to_sync1"}
    payload = list(csv.DictReader((out / "payload.tsv").open(), delimiter="\t"))
    assert {r["channel"] for r in payload} == {"u_aw", "u_w", "u_b", "u_ar", "u_r", "capture_fifo", "playback_fifo", "snapshot64"}
    for row in [*serial.values(), *payload]:
        assert float(row["slack_ns"]) >= 0, "Physical data budget failed"
    bclk = (out / "bclk_clock_latency.rpt").read_text()
    adc = (out / "adc_clock_latency.rpt").read_text()
    source_clock = field(bclk, "Source Clock Delay (SCD)")
    capture_clock = field(adc, "Destination Clock Delay (DCD)")
    # From the BCLK falling launch at phase3->0, the first receiving MCLK
    # edge is one period later. Two synchronizer stages then precede the
    # phase2->3 sample enable. Include board wiring in the 45ns ADC tCO.
    period = 1e9 / (725e6 / 59)
    clock_penalty = max(0, source_clock - capture_clock)
    required = (float(serial["bclk_clock_to_pin"]["datapath_ns"]) + 45.0
                + float(serial["adc_port_to_sync1"]["datapath_ns"])
                + clock_penalty + 2.0)
    margin = period - required
    assert abs(source_clock - capture_clock) <= 5, "Unexpected MCLK skew; review the settling model"
    assert margin > 0, "ADC may miss the intended first synchronizer edge"
    result = {"component_pass": True, "global_signoff": False,
              "scope": "private FIFO/snapshot payload and ADC settling audit only",
              "output_load_assumption_pF": 20, "external_adc_tco_and_wire_max_ns": 45,
              "setup_and_jitter_guard_ns": 2, "mclk_period_ns": period,
              "source_clock_delay_ns": source_clock, "capture_clock_delay_ns": capture_clock,
              "required_settling_ns": required, "settling_margin_ns": margin,
              "fifo_channels": 7, "snapshot_bits": 64,
              "inputs": provenance,
              "report_sha256": {p.name: sha(p) for p in out.iterdir()
                                if p.suffix in {".tsv", ".rpt"} or p.name == "audit_complete.txt"}}
    (out / "summary.json").write_text(json.dumps(result, indent=2) + "\n")
    print(f"AUDIO PAYLOAD COMPONENT PASS: 7 FIFOs, snapshot64, ADC settling margin {margin:.3f}ns; global signoff still separate")


if __name__ == "__main__":
    main()
