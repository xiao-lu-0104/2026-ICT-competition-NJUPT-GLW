"""Validate and archive the native-504 iteration without overstating coverage.

Reads existing simulation/build evidence; does not launch Vivado or program a board.
System logs may finish the STREAM phase without finishing the later UART test.
"""
import hashlib
import json
import re
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(path):
    return path.read_text(encoding="utf-8-sig")


def verify_sources(path):
    manifest = json.loads(read(path))
    for item in manifest["sources"]:
        if sha(Path(item["path"])) != item["sha256"].lower():
            raise ValueError(f"Recorded input changed: {item['path']}")
    return len(manifest["sources"])


def main():
    cases = []
    specifications = [
        ("system_native504v2_64", "soc64", 504, 64),
        ("system_native504v2_128", "soc128", 504, 128),
        ("system_compare508", "soc128", 508, 128),
        ("perf_final504", "perf128", None, 128),
        ("perf_final504_64", "perf64", None, 64),
        ("perf_final504_corrupt", "perf128_corrupt", None, 128),
    ]
    for folder, case, samples, width in specifications:
        directory = ROOT / "logs/wide_regression" / folder
        count = verify_sources(directory / "sources.json")
        log = directory / f"{case}.sim.log"
        content = read(log)
        failure_text = content
        if case == "perf128_corrupt":
            failure_text = re.sub(r"(?m)^  BURST1 \(single\)  FAIL\r?$", "", content)
        if re.search(r"\bFAIL\b|\bMISMATCH\b|\bTIMEOUT\b|Fatal:|ERROR:", failure_text):
            raise ValueError(f"Failure in {log}")
        result = dict(case=folder, width=width, log=str(log.relative_to(ROOT)),
                      log_sha256=sha(log), recorded_inputs_checked=count)
        if samples:
            match = re.search(rf"STREAM cyc=(\d+) perblk=\d+ n={samples}\b", content)
            if not match or "STREAM err=0" not in content or "[OK] STREAM PASS" not in content:
                raise ValueError(f"STREAM phase not complete: {log}")
            # Periodic diagnostics can split the raw printf line. The checker
            # emits one complete result after parsing each firmware message.
            if set(re.findall(r"\[OK\] FIR msg([123]) err=0 \(<=32\)", content)) != {"1", "2", "3"}:
                raise ValueError(f"Boot FIR golden checks missing: {log}")
            if samples == 504 and f"STREAM AXI DW={width} AR=16 AW=16: native width verified" not in content:
                raise ValueError(f"Native-width check missing: {log}")
            result.update(stream_phase="pass", block_samples=samples,
                          cpu_cycles=int(match[1]),
                          full_system_uart_phase="pass" if "==== SOC TOP ALL PASS ====" in content else "incomplete")
        elif case == "perf128_corrupt":
            if not all(marker in content for marker in (
                "PERF DMA 8192B", "[injected]", "PERF ABORT", "SOC PERF CORRUPT ALL PASS"
            )) or "MBps=" in content:
                raise ValueError("8KB corruption test did not reject invalid result")
            result.update(status="pass", dma_bytes=8192, intentional_corruption=True)
        else:
            if not all(marker in content for marker in (
                "PERF test_bytes=512", "FIR RETRIGGER PASS", "FIR E2E PASS",
                f"SOC PERF ALL PASS DW={width}"
            )) or len(re.findall(r"MBps=\d+ PASS", content)) != 4:
                raise ValueError(f"Short benchmark not complete: {log}")
            result.update(status="pass", dma_bytes=512,
                          board_bandwidth_claim=False)
        cases.append(result)

    firmware = ROOT / "logs/firmware_native504/fw.bin"
    build = ROOT / "logs/firmware_native504_check/build.json"
    verify_sources(build)
    if sha(firmware) != json.loads(read(build))["binary_sha256"].lower():
        raise ValueError("Production binary differs from current source build")
    if firmware.read_bytes() != (ROOT / "logs/firmware_native504_check/fw.bin").read_bytes():
        raise ValueError("Production and confirmation firmware differ")
    for width in (32, 64, 128):
        filename = "fw.mem" if width == 32 else f"fw{width}.mem"
        words = read(firmware.parent / filename).split()
        data = b"".join(int(word, 16).to_bytes(width // 8, "little") for word in words)
        if data[:firmware.stat().st_size] != firmware.read_bytes() or any(data[firmware.stat().st_size:]):
            raise ValueError(f"Firmware packing differs: {filename}")

    directory = ROOT / "logs/board128_build_native504_patch"
    audit = json.loads(read(directory / "firmware_audit.json"))
    if not (audit["hardware_logic_equal"] and audit["routed_ram_readback_checked"]
            and audit["hardware_input_hashes_checked"] == 26
            and audit["new_firmware_sha256"] == sha(firmware)):
        raise ValueError("Firmware ECO audit incomplete")
    timing = read(directory / "impl_timing.rpt")
    if "All user specified timing constraints are met." not in timing:
        raise ValueError("Timing not met")
    console = read(ROOT / "logs/firmware_patch_resume2_console.log")
    if "0 Errors, 41 Warnings, 120 Advisories" not in console or "FIRMWARE PATCH BUILD PASS:" not in console:
        raise ValueError("Bitstream build/DRC did not finish")
    guard = read(ROOT / "logs/firmware_patch_guard.log")
    if "FIRMWARE PATCH GUARD ALL PASS: 4 rejection cases" not in guard:
        raise ValueError("Firmware ECO guard tests incomplete")
    artifacts = {}
    for name in ("soc_board128.bit", "impl.dcp", "impl_timing.rpt", "impl_util.rpt",
                 "package_drc.rpt", "cdc.rpt", "firmware_audit.json"):
        path = directory / name
        artifacts[name] = dict(bytes=path.stat().st_size, sha256=sha(path))
    summary = dict(
        firmware_sha256=sha(firmware), firmware_bytes=firmware.stat().st_size,
        cases=cases, firmware_guard_rejection_cases=4, artifacts=artifacts,
        limitations=["Later UART echo phase incomplete in three system logs",
                     "Full 8KB four-mode positive benchmark awaits board validation",
                     "130MHz setup margin is near zero; CDC review remains open",
                     "Performance numbers here are simulation results; no new board measurement"],
    )
    output = ROOT / "logs/wide_regression/native504_validation.json"
    output.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print("NATIVE504 EVIDENCE VERIFIED: 3 STREAM phases, 2 short benchmarks, 1 8KB rejection")
    print("UART echo and full 8KB positive board sweep remain unverified in this iteration")
    print(output)


if __name__ == "__main__":
    main()
