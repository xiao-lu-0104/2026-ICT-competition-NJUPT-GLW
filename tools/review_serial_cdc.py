"""Classify serial-candidate CDC rows; no Vivado waivers are created.

FIFO payload classification requires the separate publication-delay audit;
Gray pointers require all ten physical skew groups and protocol regressions.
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
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    base = r"(core_inst0/axi_async_bridge_inst0/(?:u_aw|u_w|u_b|u_ar|u_r))"
    irqs = {
        ("core_inst0/dma6_inst0/irq_q_reg[5:0]/C", "core_inst0/dma_irq_q1_reg[5:0]/D"),
        ("core_inst0/uart_inst0/irq_q_reg/C", "core_inst0/uart_irq_q1_reg/D"),
    }
    counts = collections.Counter()
    groups, payloads, seen_irqs = set(), set(), set()
    rows, unknown = [], []
    for line in args.report.read_text().splitlines():
        if not re.match(r"^\s*\d+\s+CDC-\d+\s", line):
            continue
        f = re.split(r"\s{2,}", line.strip())
        if len(f) != 8:
            unknown.append({"unparsed": line})
            continue
        _, ident, severity, description, depth, exception, src, dst = f
        kind = None
        mem = re.fullmatch(base + r"/mem_r_reg[^/]*(?:/[^/]+)*/CLK", src)
        ps = re.fullmatch(base + r"/(?:[rw]gray_r|[rw]bin_r)_reg\[[\d:]+\]/C", src)
        pd = re.fullmatch(base + r"/([rw]gray_[rw]q1)_reg\[[\d:]+\]/D", dst)
        if mem and ident in {"CDC-1", "CDC-13", "CDC-15"}:
            kind = "fifo_payload_requires_publication_delay_audit"
            payloads.add(mem[1])
        elif ps and pd and ps[1] == pd[1] and depth == "2" and ident in {"CDC-3", "CDC-6"}:
            kind = "gray_pointer_requires_skew_audit"
            groups.add(pd[1] + "/" + pd[2])
        elif (src, dst) in irqs and depth == "2" and ident in {"CDC-3", "CDC-6"}:
            kind = "two_stage_interrupt_level"
            seen_irqs.add((src, dst))
        record = dict(id=ident, severity=severity, source=src, destination=dst,
                      depth=depth, classification=kind)
        rows.append(record)
        if kind is None:
            unknown.append(record)
        else:
            counts[kind] += 1
    passed = bool(rows) and not unknown and len(groups) == 10 and len(payloads) == 5 and seen_irqs == irqs
    result = dict(classification_pass=passed, physical_audits_required=True,
                  report_sha256=hashlib.sha256(args.report.read_bytes()).hexdigest(),
                  rows=len(rows), categories=dict(counts), pointer_groups=sorted(groups),
                  payload_channels=sorted(payloads), unknown=unknown,
                  note="Classification is a review record, not a waiver or standalone CDC signoff.")
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: result[k] for k in ("classification_pass", "rows", "categories")}))
    if not passed:
        raise SystemExit("Unreviewed or missing CDC paths")


if __name__ == "__main__":
    main()
