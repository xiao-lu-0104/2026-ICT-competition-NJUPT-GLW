"""Classify every reported audio-candidate CDC row against reviewed protocols.

This emits a review record, not Vivado waivers. Physical Gray/payload/snapshot
audits and functional regressions remain separate requirements.
"""
import argparse
import collections
import hashlib
import json
import re
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("output_json", type=Path)
    args = parser.parse_args()
    fifo = r"core_inst0/(?:axi_async_bridge_inst0/(?:u_aw|u_w|u_b|u_ar|u_r)|audio_io/(?:capture_fifo|playback_fifo))"
    counts, severities, groups = collections.Counter(), collections.Counter(), set()
    rows, unknown, snapshots = [], [], set()
    singles = {
        ("uart_rxd", "core_inst0/uart_inst0/rxd_sync_reg[0]/D"),
        ("adc_din", "core_inst0/audio_io/adc_s1_reg/D"),
        ("core_inst0/uart_inst0/irq_q_reg/C", "core_inst0/uart_irq_q1_reg/D"),
        ("core_inst0/dma6_inst0/irq_q_reg[5:0]/C", "core_inst0/dma_irq_q1_reg[5:0]/D"),
        ("core_inst0/audio_io/audio_reset_s2_reg/C", "core_inst0/audio_io/audio_ready_s1_reg/D"),
        ("core_inst0/audio_io/data_reset_s2_reg/C", "core_inst0/audio_io/data_ready_s1_reg/D"),
        ("core_inst0/audio_snapshot/req_seen_reg/C", "core_inst0/audio_snapshot/ack_s1_reg/D"),
        ("core_inst0/audio_snapshot/req_toggle_reg/C", "core_inst0/audio_snapshot/req_s1_reg/D"),
    }
    resets = {
        ("reset_n", "core_inst0/rst_cpu_s1_reg/CLR"),
        ("reset_n", "core_inst0/rst_dat_s1_reg/CLR"),
        ("reset_n", "core_inst0/audio_snapshot/reset_s1_reg/CLR"),
        ("core_inst0/audio_io_reset_n_reg/C", "core_inst0/audio_io/audio_reset_s1_reg/CLR"),
        ("core_inst0/audio_io_reset_n_reg/C", "core_inst0/audio_io/dac_reset_s1_reg/CLR"),
    }
    seen_singles, seen_resets = set(), set()
    for line in args.report.read_text().splitlines():
        if not re.match(r"^\s*\d+\s+CDC-\d+\s", line):
            continue
        f = re.split(r"\s{2,}", line.strip())
        if len(f) != 8:
            unknown.append({"unparsed": line});continue
        _, ident, severity, description, depth, exception, src, dst = f
        kind = None
        mem = re.match(r"(" + fifo + r")/mem_r_reg[^/]*(?:/[^/]+)*/CLK$", src)
        pointer_src = re.match(r"(" + fifo + r")/(?:[rw]gray_r|[rw]bin_r)_reg\[[\d:]+\]/C$", src)
        pointer_dst = re.match(r"(" + fifo + r")/([rw]gray_[rw]q1)_reg\[[\d:]+\]/D$", dst)
        if mem and ident in {"CDC-1", "CDC-13", "CDC-15"}:
            kind = "fifo_payload_requires_physical_budget"
        elif (pointer_src and pointer_dst and pointer_src[1] == pointer_dst[1]
              and depth == "2" and ident in {"CDC-3", "CDC-6"}):
            kind = "gray_requires_14_group_skew_audit"
            groups.add(pointer_dst[1] + "/" + pointer_dst[2])
        elif (re.fullmatch(r"core_inst0/audio_snapshot/source_hold_reg\[\d+\]/C", src)
              and re.fullmatch(r"core_inst0/audio_snapshot/(?:rx_overruns|tx_underruns)_reg\[\d+\]/D", dst)
              and ident == "CDC-15"):
            kind = "snapshot_requires_handshake_and_64bit_budget";snapshots.add(src)
        elif (src, dst) in singles and depth == "2" and ident in {"CDC-3", "CDC-6"}:
            kind = "two_stage_level_or_toggle";seen_singles.add((src,dst))
        elif (src, dst) in resets and depth == "2" and ident == "CDC-9":
            kind = "async_assert_sync_release";seen_resets.add((src,dst))
        record = dict(id=ident,severity=severity,source=src,destination=dst,
                      synchronizer_depth=depth,classification=kind)
        rows.append(record);severities[ident]+=1
        if kind is None:unknown.append(record)
        else:counts[kind]+=1
    if (unknown or len(groups)!=14 or len(snapshots)!=64 or seen_singles!=singles or seen_resets!=resets):
        result={"classification_complete":False,"unknown":unknown,"gray_groups":len(groups),
                "snapshot_bits":len(snapshots),"missing_singles":sorted(singles-seen_singles),
                "missing_resets":sorted(resets-seen_resets)}
        args.output_json.write_text(json.dumps(result,indent=2)+"\n")
        raise SystemExit("CDC review incomplete; inspect " + str(args.output_json))
    result={"classification_complete":True,"global_signoff":False,"waivers_installed":False,
            "report_sha256":hashlib.sha256(args.report.read_bytes()).hexdigest(),
            "review_script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "protocol_counts":dict(counts),"raw_rule_counts":dict(severities),
            "gray_groups":sorted(groups),"snapshot_bits":64,"rows":rows,
            "limitations":"Classification alone is insufficient: require routed 14-group/64-bit Gray, seven FIFO payloads, held snapshot bus, ADC settling, UART first-stage fanout proof and functional reset/ownership tests. DMA IRQ bits are independent sticky levels, not an atomic bus."}
    args.output_json.write_text(json.dumps(result,indent=2)+"\n")
    print(f"CDC REVIEW COMPLETE: {len(rows)} rows, zero unclassified; raw Critical rows retained; physical and functional evidence still required")


if __name__ == "__main__":
    main()
