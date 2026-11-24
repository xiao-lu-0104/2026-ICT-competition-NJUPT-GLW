"""Read-only check of the known L054 releases, rollback and archived evidence.

This does not program hardware, rerun signoff, or claim a fresh board test.
Run from anywhere: python tools/check_release_artifacts.py
"""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def main():
    known = [
        ("normal_L054", "board128_build_p09_cpu71_eco", "firmware_p09_cpu71",
         "cd493933d9f374a2bffe151ba2759d53fdd44435b01c832f83f35a42d25ce1b5",
         "a19783b66463071b605c4f694710c7913b8a7d3559f5e14150ac13ca17949c5f",
         "board_p09_cpu71_validation_v2"),
        ("latency_only_L054", "board128_build_p09_cpu71_latency", "firmware_latency_cpu71_uart",
         "f13f2d94ceba423d8185617297fa7ab44e86909f88125a9e54133791309a2dae",
         "c7d4312e885173b6b0c3675fa5e600aacab1563021f7ec04003ed25f536f573f",
         "board_p09_cpu71_latency_validation"),
        ("rollback_L044", "board128_build_p02_margin", "firmware_ab_release_v2",
         "f5c67d758d093b93661c26dad8005fa8478b4fed671d4feb76655faf199d618d",
         "81305a7992e4ad8c9e3822f603e7b0c3fcb48daaea56d1911da6b48dbf19b00f", None),
    ]
    result = {"scope": "offline integrity of known artifacts and archived evidence; no fresh board test",
              "releases": [], "hardware_inputs_checked": 0}
    for name, build, firmware, bit_sha, fw_sha, board_logs in known:
        out = ROOT / "logs" / build
        bit = out / "soc_board128.bit"
        fw = ROOT / "logs" / firmware / "fw.bin"
        require(digest(bit) == bit_sha, f"Bit hash mismatch: {name}")
        require(digest(fw) == fw_sha, f"Firmware hash mismatch: {name}")
        item = {"name": name, "bit": str(bit.relative_to(ROOT)), "bit_sha256": bit_sha,
                "firmware": str(fw.relative_to(ROOT)), "firmware_sha256": fw_sha}
        if board_logs:
            audit = load(out / "validation_audit.json")
            require(audit["board_tested"] and not audit["remaining"], f"Incomplete audit: {name}")
            require(audit["bit_sha256"] == bit_sha, f"Wrong audit image: {name}")
            require(audit["normal_cpu71_restored"], f"Missing normal restoration: {name}")
            require(audit["effective_cpu_hz"] == 71724138 and audit["data_hz"] == 130000000,
                    f"Wrong clocks: {name}")
            # Re-read the actual final report, not just its JSON summary.
            rows = []
            for line in (out / "audit_timing_summary.rpt").read_text().splitlines():
                values = line.split()
                if len(values) == 12:
                    try:
                        rows.append([float(v) for v in values])
                    except ValueError:
                        pass
            require(bool(rows), f"Missing global STA: {name}")
            timing = rows[0]
            require(all(timing[i] >= 0 for i in (0, 4, 8)) and
                    all(timing[i] == 0 for i in (2, 6, 10)), f"STA failed: {name}")
            ram = load(out / "firmware_init_check.json")
            require(ram["match"] and ram["banks"] == 16 and ram["image_bytes"] == 65536 and
                    ram["firmware_bytes"] == fw.stat().st_size and ram["mismatched_bytes"] == 0,
                    f"INIT audit failed: {name}")
            logs = ROOT / "logs" / board_logs
            for file, expected in audit["logs"].items():
                require(digest(logs / file) == expected, f"Archived board log changed: {name}/{file}")
            item.update(archived_board_log_files_checked=len(audit["logs"]),
                        WNS_ns=timing[0], WHS_ns=timing[4], WPWS_ns=timing[8],
                        resources=audit["resources"])
        result["releases"].append(item)
    manifest = load(ROOT / "logs/board128_build_p09_cpu71_eco/source_manifest.json")
    for source in manifest["inputs"]:
        path = Path(source["path"])
        if path.suffix.lower() in (".v", ".xdc"):
            require(digest(path) == source["sha256"], f"L054 hardware input changed: {path}")
            result["hardware_inputs_checked"] += 1
    result["source_scope"] = "L054 manifest RTL/XDC only; new unintegrated audio and changed build tools excluded"
    result["rebuild_method"] = "L054 remains the documented localized clock/INIT ECO, not a new full RTL build"
    out = ROOT / "logs/release_offline_check"
    out.mkdir(parents=True, exist_ok=True)
    (out / "summary.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"RELEASE OFFLINE CHECK PASS: {len(known)} known images, "
          f"{result['hardware_inputs_checked']} RTL/XDC inputs, archived board logs and final STA/INIT records")


if __name__ == "__main__":
    main()
