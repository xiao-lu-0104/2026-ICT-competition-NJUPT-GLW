"""Compare captured signed 16-bit FIR output against exact Q1.15 convolution.

python tools/check_fir_rrmse.py coeff_q15.csv wave.csv --output result.json
Reference coefficients are the actual 82 integers loaded into the FPGA.
The precision criterion is RRMSE < 0.1%, not a maximum-LSB threshold.
"""
import argparse
import csv
import json
import math
from pathlib import Path

from load_fir_coefficients import read_coefficients


def evaluate(coefficients, samples, actual):
    if not samples or len(samples)!=len(actual):
        raise ValueError("Input/output lengths must be equal and nonzero")
    if any(not -32768<=value<=32767 for value in samples+actual):
        raise ValueError("Samples must be signed 16-bit values")
    reference=[sum(samples[n-k]*c for k,c in enumerate(coefficients) if n>=k)/32768.0
               for n in range(len(samples))]
    quantized=[max(-32768,min(32767,round(value))) for value in reference]
    energy=sum(value*value for value in reference)
    error=sum((got-ref)**2 for got,ref in zip(actual,reference))
    ratio=math.sqrt(error/energy) if energy else None
    return {"samples":len(samples), "coefficients":82,
            "reference":"unrounded convolution of actual signed Q1.15 input/coefficients; output in LSB units",
            "rrmse":ratio,"rrmse_percent":None if ratio is None else 100*ratio,
            "reference_energy":energy,"error_energy":error,
            "reference_out_of_range_samples":sum(not -32768<=value<=32767 for value in reference),
            "bit_exact_max_error_lsb":max(abs(a-b) for a,b in zip(actual,quantized)),
            "precision_pass":ratio is not None and ratio<0.001,
            "zero_reference_note":None if energy else "Relative RMS is undefined for zero reference energy; use a nonzero test signal"}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("coefficients")
    parser.add_argument("capture")
    parser.add_argument("--output",required=True)
    args=parser.parse_args()
    with open(args.capture,encoding="utf-8-sig",newline="") as source:
        rows=list(csv.DictReader(source))
    report=evaluate(read_coefficients(args.coefficients),[int(r["input"]) for r in rows],
                    [int(r["output"]) for r in rows])
    path=Path(args.output);path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf-8")
    print(json.dumps(report,ensure_ascii=False,indent=2))
    raise SystemExit(0 if report["precision_pass"] and report["bit_exact_max_error_lsb"]==0 else 1)


if __name__=="__main__":
    main()
