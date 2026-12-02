"""Host protocol and scoring-metric tests; no FPGA or serial port required."""
import binascii
import importlib.util
import struct
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_fir_rrmse import evaluate
from load_fir_coefficients import read_coefficients, upload
from measure_uart_latency import measure, reference


class LoaderPort:
    def __init__(self, corrupt=False):
        self.lines=[]; self.words=[]; self.corrupt=corrupt
    def reset_input_buffer(self):
        self.lines.clear()
    def write(self, data):
        if data==b"c":
            self.lines.append(b"COEFF82 READY\n")
        elif len(data.strip())==4:
            value=int(data,16)
            self.words.append(value)
            self.lines.append(f"COEFF82 ACK {len(self.words)-1}\n".encode())
        else:
            expected=binascii.crc32(struct.pack("<82H", *self.words))
            if int(data,16)!=expected:
                raise AssertionError("Host CRC does not match coefficient bytes")
            self.lines.append(b"COEFF82 ABORT: CRC\n" if self.corrupt else
                              b"COEFF82 PASS: 82 taps and impulse verified\n")
        return len(data)
    def readline(self):
        return self.lines.pop(0) if self.lines else b""


class LatencyPort:
    def reset_input_buffer(self):
        self.data=b""
    def write(self, data):
        if data!=b"t":
            self.data=struct.pack("<4h", *reference(list(struct.unpack("<4h",data))))
        return len(data)
    def readline(self):
        return b"LATENCY READY N=4 Q15 h0=16384 h1=-8192 h81=4096\n"
    def read(self, size):
        part=self.data[:size]; self.data=self.data[size:]; return part


class ComplianceTests(unittest.TestCase):
    def test_82_independent_signed_coefficients_and_crc(self):
        coefficients=[-32768]+[i*11-400 for i in range(80)]+[32767]
        port=LoaderPort()
        self.assertTrue(upload(port,coefficients).startswith("COEFF82 PASS"))
        self.assertEqual(port.words, [v & 65535 for v in coefficients])
    def test_device_crc_rejection(self):
        with self.assertRaisesRegex(RuntimeError,"CRC"):
            upload(LoaderPort(corrupt=True),[123]*82)
    def test_csv_length_range_and_integer(self):
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/"coeff.csv"
            path.write_text("\n".join(str(i-41) for i in range(82)),encoding="utf-8-sig")
            self.assertEqual(read_coefficients(path),list(range(-41,41)))
            for invalid in ([1]*81,[32768]*82,[0.5]*82):
                path.write_text(",".join(map(str,invalid)),encoding="utf-8")
                with self.assertRaises(ValueError): read_coefficients(path)
    def test_rms_is_not_max_absolute_32lsb(self):
        result=evaluate([32767]+[0]*81,[1],[2])
        self.assertEqual(result["bit_exact_max_error_lsb"],1)
        self.assertFalse(result["precision_pass"])
    def test_normal_rms_and_bit_exact(self):
        samples=[10000,-12000,16000,-14000]*64
        coeff=[16384]+[0]*80+[-8192]
        raw=[sum(samples[n-k]*c for k,c in enumerate(coeff) if n>=k)/32768
             for n in range(len(samples))]
        actual=[round(v) for v in raw]
        result=evaluate(coeff,samples,actual)
        self.assertEqual(result["bit_exact_max_error_lsb"],0)
        self.assertTrue(result["precision_pass"])
    def test_zero_energy_does_not_claim_relative_precision(self):
        result=evaluate([0]*82,[0]*4,[0]*4)
        self.assertIsNone(result["rrmse"])
        self.assertFalse(result["precision_pass"])
    def test_saturation_does_not_hide_raw_reference_error(self):
        result=evaluate([32767]*82,[32767]*100,[32766]+[32767]*99)
        self.assertGreater(result["reference_out_of_range_samples"],0)
        self.assertFalse(result["precision_pass"])
    def test_pc_timing_requires_matching_results(self):
        samples=[12345,-23456,30000,-10000]
        result=measure(LatencyPort(),samples)
        self.assertEqual(result["output"],[6172,-14814,20864,-12500])
        self.assertGreaterEqual(result["first_matching_output_us"],0)


if __name__=="__main__":
    unittest.main()
