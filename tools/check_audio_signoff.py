"""Gate an offline audio bitstream candidate; this never certifies board audio.

Usage: python tools/check_audio_signoff.py BUILD RAW_AUDIT PAYLOAD_AUDIT UART_RUN DMA_RUN CPU_RUN OWNER_RUN PREFILL_RUN OUTPUT_JSON
Run component checkers first. Any failed/missing/stale evidence aborts.
"""
import csv
import hashlib
import json
import re
import sys
from pathlib import Path

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


def provenance(directory, dcp):
    entries = list(csv.DictReader((directory / "provenance.tsv").open(), delimiter="\t"))
    assert len(entries) == 2
    assert any(x["input"] == "checkpoint" and Path(x["path"]).resolve() == dcp for x in entries)
    for row in entries:
        assert sha(row["path"]) == row["sha256"], "Stale audit input: " + row["path"]


def main():
    assert len(sys.argv) == 10, __doc__
    build, raw, payload, uart, dma, cpu, owner, prefill, output = [Path(x).resolve() for x in sys.argv[1:]]
    dcp = build / "impl.dcp"
    manifest = read_json(build / "source_manifest.json")
    for row in manifest["inputs"]:
        assert sha(row["path"]) == row["sha256"], "Build input changed: " + row["path"]
    provenance(raw, dcp);provenance(payload, dcp)
    status = dict(csv.reader((raw / "raw_status.tsv").open(), delimiter="\t"))
    assert float(status["setup_wns_ns"]) >= 0, "Setup timing failed"
    assert float(status["hold_wns_ns"]) >= 0, "Hold timing failed"
    assert status["drc_errors"] == "0"
    assert status["uart_first_stage_only_drives_second"] == "1"
    assert status["output_load_assumption_pF"] == "20"
    for label, expected in [("cpu_period_ns", 1000/71.724137931),
                            ("data_period_ns", 1000/130), ("audio_period_ns", 59000/725)]:
        assert abs(float(status[label])-expected) <= .001, "Clock/profile mismatch"
    timing = (raw / "timing.rpt").read_text()
    header = timing.index("WNS(ns)")
    row = next(line.split() for line in timing[header:].splitlines()[1:]
               if re.match(r"^\s*[-+]?\d+\.\d+\s", line))
    assert len(row) == 12 and all(int(row[i]) == 0 for i in (2, 6, 10)), "Nonzero failing endpoints"
    assert all(float(row[i]) >= 0 for i in (0, 4, 8)), "Setup/hold/pulse failure"
    assert re.search(r"^(?:All user specified timing constraints are met\.|Timing constraints are met\.)$", timing, re.M)
    for check in ("no_clock", "unconstrained_internal_endpoints", "multiple_clock", "generated_clocks", "loops"):
        assert re.search(r"checking " + check + r" \(0\)", timing), "Timing coverage failure: " + check
    gray = (raw / "gray.rpt").read_text()
    assert len(re.findall(r"^Slack \(MET\)", gray, re.M)) == 14 and "VIOLATED" not in gray
    assert len((raw / "bram_reset_sources.tsv").read_text().splitlines()) == 1
    route = (raw / "route_status.rpt").read_text()
    assert re.search(r"# of nets with routing errors\.+\s*:\s*0\s*:", route)
    drc = (raw / "drc.rpt").read_text()
    rules = set(re.findall(r"^\|\s*([A-Z]+-\d+)\s*\|\s*(?:Warning|Advisory)\s*\|", drc, re.M))
    assert rules <= {"DPIP-1", "DPOP-1", "DPOP-2", "PLCK-23", "REQP-31"}, "Unreviewed DRC rule"
    init = read_json(raw / "init_verification.json")
    assert init["init_component_pass"] and init["verified_sram_bytes"] == 65536
    for p, digest in init["input_sha256"].items():
        assert sha(p) == digest, "Stale INIT evidence"
    cdc = read_json(raw / "cdc_review.json")
    assert cdc["classification_complete"] and not cdc["waivers_installed"]
    assert sha(raw / "cdc.rpt") == cdc["report_sha256"]
    assert sha(Path(__file__).with_name("review_audio_cdc.py")) == cdc["review_script_sha256"]
    bundle = read_json(payload / "summary.json")
    assert bundle["component_pass"] and bundle["settling_margin_ns"] > 0
    for name, digest in bundle["report_sha256"].items():
        assert sha(payload / name) == digest, "Stale payload report"
    uart_log = uart / "audio_uart_soc.sim.log"
    text = uart_log.read_text()
    assert "SOC AUDIO UART COMMANDS ALL PASS" in text
    assert not re.search(r"\bFAIL\b|Fatal:|ERROR:|TIMEOUT", text)
    tested = read_json(uart / "sources.json")
    tested_by_path = {str(Path(r["path"]).resolve()).lower():r["sha256"].lower() for r in tested["sources"]}
    for row in manifest["inputs"]:
        p = Path(row["path"])
        if p.suffix == ".v":
            assert tested_by_path.get(str(p.resolve()).lower()) == row["sha256"].lower(), "UART test did not cover actual build RTL: " + str(p)
    test_evidence = []
    for directory, names in [(dma, ["wide64", "wide128", "wide128_stall"]), (cpu, ["audio_cpu_smoke"]), (owner, ["fir_audio_owner"]), (prefill, ["dma_audio_prefill"])]:
        test_manifest = read_json(directory / "sources.json")
        if directory == dma:
            assert test_manifest["audio_dma_candidate"], "DMA tests exercised the grading module"
        for row in test_manifest["sources"]:
            assert sha(row["path"]).lower() == row["sha256"].lower(), "Test source changed after verification"
        required_module = "fir_wrap_audio.v" if directory == owner else "dma6_audio.v"
        assert any(Path(row["path"]).name == required_module for row in test_manifest["sources"])
        for name in names:
            path = directory / (name + ".sim.log")
            log = path.read_text()
            assert "ALL PASS" in log and not re.search(r"\bFAIL\b|Fatal:|ERROR:|TIMEOUT", log)
            test_evidence.append(path)
        test_evidence.append(directory / "sources.json")
    result = {"offline_bit_candidate_authorized": True, "board_audio_verified": False,
              "scheduler_enabled": False, "grading_image_replaced": False,
              "dcp": str(dcp), "dcp_sha256":sha(dcp), "output_load_assumption_pF":20,
              "reviewed_drc_rules_retained":sorted(rules),
              "limitations":"PCM1808/PCM5102A analog paths, actual pin orientation/clock waveforms and stable xrun counters still require board testing. M22 clock-input routing override is retained and reported. This candidate disables the scheduler and does not replace grading L054.",
              "evidence_sha256":{str(p):sha(p) for p in [build/"source_manifest.json",raw/"timing.rpt",raw/"raw_status.tsv",raw/"gray.rpt",raw/"cdc_review.json",raw/"init_verification.json",payload/"summary.json",uart_log,uart/"sources.json",*test_evidence]}}
    output.write_text(json.dumps(result,indent=2)+"\n")
    print("AUDIO OFFLINE SIGNOFF PASS: may generate a separate audio candidate; board audio remains unverified")


if __name__ == "__main__":
    main()
