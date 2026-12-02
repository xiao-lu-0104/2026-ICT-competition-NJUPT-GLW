"""Manual filming helper. No hardware action occurs until a command is run.

Run from this folder: python demo.py sym|asym|crc|latency|wave [--port COM12]
"""
import argparse
import binascii
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import time
from datetime import datetime

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
COEFF_DIR=HERE/"demo_coefficients"
MEASUREMENTS=ROOT/"logs"/"manual_demo"

def child(args,log,show=False):
    with log.open('w',encoding='utf-8') as output:
        proc=subprocess.Popen([sys.executable,*map(str,args)],cwd=ROOT,
                              stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf-8',errors='replace')
        for line in proc.stdout:
            output.write(line);output.flush()
            if show and (line.startswith(('COEFF82 READY','COEFF82 MODE','COEFF82 PASS','COEFF82 ABORT','COEFF82 FAIL',
                                         'WAVE MODEL','WAVE ERR','WAVE DONE')) or line.strip() in {'COEFF82 ACK 0','COEFF82 ACK 40','COEFF82 ACK 81'}):
                print(line,end='',flush=True)
        if proc.wait():
            print('\n'.join(log.read_text(encoding='utf-8').splitlines()[-10:]),flush=True)
            raise RuntimeError(f'Command failed; see {log}')

def crc_demo(port,out):
    import serial
    with serial.Serial(port,115200,timeout=.25,write_timeout=3) as p,(out/'crc_raw.bin').open('wb') as raw:
        def line():
            b=p.readline();raw.write(b);raw.flush();return b.decode('ascii',errors='replace').strip()
        def until(prefix,timeout=15):
            end=time.monotonic()+timeout
            while time.monotonic()<end:
                s=line()
                if s.startswith(prefix):return s
                if 'FAIL' in s:raise RuntimeError(s)
            raise TimeoutError(prefix)
        def wave():
            p.write(b'w');rows=[];zero=False;end=time.monotonic()+20
            while time.monotonic()<end:
                s=line()
                if s=='WAVE ERR=0':zero=True
                if re.fullmatch(r'-?\d+,-?\d+',s):rows.append(s)
                if s=='WAVE DONE':break
                if 'FAIL' in s:raise RuntimeError(s)
            if len(rows)!=256 or not zero:raise RuntimeError('Wave self-check incomplete')
            return rows
        p.reset_input_buffer();before=wave()
        p.write(b'c');print(until('COEFF82 READY'),flush=True)
        values=[16384]+[0]*81
        for i,v in enumerate(values):
            p.write(f'{v&65535:04X}\n'.encode())
            if until(f'COEFF82 ACK {i}')!=f'COEFF82 ACK {i}':raise RuntimeError('ACK mismatch')
        crc=binascii.crc32(struct.pack('<82h',*values))^1
        p.write(f'{crc:08X}\n'.encode());print(until('COEFF82 ABORT: CRC'),flush=True)
        after=wave()
        if before!=after:raise RuntimeError('Output changed after rejected CRC')
        print('CRC rejection verified: all 256 output samples unchanged.')
        (out/'crc_result.json').write_text(json.dumps({'intentional_bad_crc_rejected':True,'unchanged_samples':256})+'\n')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('step',choices=['sym','asym','crc','latency','wave'])
    parser.add_argument('--port',default='COM12')
    args=parser.parse_args()
    if args.step=='wave':
        subprocess.run([sys.executable,str(ROOT/'tools/plot_serial_wave.py'),args.port,'--output-dir',str(MEASUREMENTS/'plots')],cwd=ROOT,check=True)
        return
    out=MEASUREMENTS/datetime.now().strftime('%Y%m%d_%H%M%S_%f')
    out.mkdir(parents=True)
    if args.step in ('sym','asym'):
        coeff=COEFF_DIR/('coeff_lowpass_q15.csv' if args.step=='sym' else 'coeff_asymmetric_q15.csv')
        child([ROOT/'tools/load_fir_coefficients.py',coeff,'--port',args.port,'--capture-wave',out/'wave.csv'],out/'upload.log',True)
        child([ROOT/'tools/check_fir_rrmse.py',coeff,out/'wave.csv','--output',out/'precision.json'],out/'precision.log')
        data=json.loads((out/'precision.json').read_text())
        print(f"Relative RMS error: {data['rrmse_percent']:.6f}% (requirement <0.1%)")
        print(f"Bit-exact maximum error: {data['bit_exact_max_error_lsb']} LSB")
    elif args.step=='crc':crc_demo(args.port,out)
    else:
        child([ROOT/'tools/measure_uart_latency.py','--port',args.port,'--runs','10','--output',out/'latency.json'],out/'latency.log')
        data=json.loads((out/'latency.json').read_text())
        print('PC -> USB/UART -> DMA/FIR -> UART -> PC; matching output verified in all 10 runs.')
        print(f"Response time: median={data['median_us']/1000:.4f} ms, min={data['min_us']/1000:.4f} ms, max={data['max_us']/1000:.4f} ms")
    print('Raw measurements:',out)

if __name__=='__main__':main()
