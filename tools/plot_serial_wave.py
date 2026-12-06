# -*- coding: utf-8 -*-
"""Host-side capture + plot for the firmware 'w' square-wave demo.

Usage:
    python tools/plot_serial_wave.py COM7                # capture from board
    python tools/plot_serial_wave.py COM7 -b 115200      # explicit baud

Flow: open serial -> send 'w' -> read until "WAVE DONE" -> parse
"WAVE N=... P=... A=...", "WAVE ERR=...", then N lines of "in,out",
Plot the input and the actual output for the currently loaded coefficients.
"""
import argparse
import os
import sys
import time
from datetime import datetime

import serial
import serial.tools.list_ports


def read_wave(port, baud, settle=0.2, total_timeout=60.0):
    ser = serial.Serial(port, baud, timeout=1.0)
    time.sleep(settle)
    ser.reset_input_buffer()
    ser.write(b'w')
    t0 = time.time()
    meta = {}
    pairs = []
    done = False
    print('sent  w  to %s @ %d ...' % (port, baud))
    while time.time() - t0 < total_timeout:
        raw = ser.readline()
        if not raw:
            continue
        line = raw.decode('ascii', 'ignore').strip()
        if not line:
            continue
        if line.startswith('WAVE DONE'):
            done = True
            break
        if line.startswith('WAVE N='):
            meta['banner'] = line
            print('  ' + line)
            continue
        if line.startswith('WAVE ERR='):
            meta['err'] = int(line.split('=', 1)[1])
            print('  ' + line)
            continue
        if line.startswith('WAVE MODEL='):
            meta['model'] = line.split('=', 1)[1]
            print('  ' + line)
            continue
        if line.startswith('WAVE FAIL'):
            raise RuntimeError('firmware reported WAVE FAIL (dma/run error)')
        if ',' in line:
            a, b = line.split(',', 1)
            try:
                pairs.append((int(a), int(b)))
            except ValueError:
                pass
    ser.close()
    if not done:
        raise RuntimeError('timeout waiting for "WAVE DONE" '
                           '(got %d sample lines)' % len(pairs))
    return meta, pairs


def plot_and_save(pairs, meta, port, show=True, outdir=None):
    xs = [p[0] for p in pairs]
    ys = [p[1] for p in pairs]
    n = len(pairs)
    err = meta.get('err')
    print('received %d samples (in range %d..%d, out range %d..%d)'
          % (n, min(xs), max(xs), min(ys), max(ys)))

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    outdir = outdir or os.path.join(root, 'logs', 'manual_demo', 'plots')
    os.makedirs(outdir, exist_ok=True)
    stamp = datetime.now().strftime('%m%d_%H%M%S')
    stem = os.path.join(outdir, 'wave_serial_%s_%s' % (port, stamp))
    with open(stem + '.csv', 'w', encoding='ascii') as f:
        f.write('n,in,out\n')
        for i, (a, b) in enumerate(pairs):
            f.write('%d,%d,%d\n' % (i, a, b))

    import matplotlib.pyplot as plt
    plt.rcParams['font.sans-serif'] = ['Microsoft YaHei', 'SimHei', 'DejaVu Sans']
    plt.rcParams['axes.unicode_minus'] = False
    fig, ax = plt.subplots(2, 1, figsize=(10, 6), sharex=True)
    ax[0].plot(range(n), xs, color='#2244aa', lw=1.2)
    ax[0].set_ylabel('Input (square wave, Q1.15)')
    ax[0].grid(True, alpha=0.35)
    ax[1].plot(range(n), ys, color='#0a8f3c', lw=1.6)
    ax[1].set_ylabel('FIR output (Q1.15)')
    ax[1].set_xlabel('Sample index n')
    ax[1].grid(True, alpha=0.35)
    title = 'Hardware FIR: input and output with current coefficients (N=%d' % n
    if err is not None:
        title += ', bit-exact error ERR=%d' % err
    title += ')'
    if meta.get('model'):
        title += '\n' + meta['model']
    ax[0].set_title(title, fontsize=11)
    fig.tight_layout()
    png = stem + '.png'
    fig.savefig(png, dpi=150)
    print('saved  %s' % png)
    print('saved  %s' % (stem + '.csv'))
    if show:
        try:
            plt.show()
        except Exception:
            pass
    return stem


def _selftest():
    """Round-trip the parser/plotter with model data, no board needed."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from fir_golden import (design_lowpass, rne_shift, clamp16,
                            TAPS, SCALE, NMAX)
    P, A = 12, 16000
    cq = [clamp16(round(v * SCALE)) for v in design_lowpass()]
    hf = [cq[min(j, TAPS - 1 - j)] for j in range(TAPS)]
    xs = [A if (n // (P // 2)) % 2 == 0 else -A for n in range(NMAX)]
    ys = []
    for n in range(NMAX):
        acc = 0
        for j in range(TAPS):
            if n - j >= 0:
                acc += hf[j] * xs[n - j]
        r = rne_shift(abs(acc), 15)
        r = min(r, 32767 if acc >= 0 else 32768)
        ys.append(r if acc >= 0 else -r)

    stream = [b'WAVE N=256 P=12 A=16000\n', b'WAVE ERR=0\n']
    for a, b in zip(xs, ys):
        stream.append(('%d,%d\n' % (a, b)).encode('ascii'))
    stream.append(b'WAVE DONE\n')

    class _FakeSerial(object):
        def __init__(self, port, baud, timeout=1.0):
            self._q = list(stream)
        def reset_input_buffer(self):
            pass
        def write(self, data):
            assert data == b'w'
            return len(data)
        def readline(self):
            return self._q.pop(0) if self._q else b''
        def close(self):
            pass

    orig = serial.Serial
    serial.Serial = _FakeSerial
    try:
        meta, pairs = read_wave('SELFTEST', 115200)
        assert len(pairs) == 256, 'got %d samples' % len(pairs)
        assert meta.get('err') == 0
        plot_and_save(pairs, meta, 'SELFTEST', show=False)
    finally:
        serial.Serial = orig
    print('selftest OK: parsed 256 samples, ERR=0, plot+CSV written')
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('port', nargs='?', help='serial port, e.g. COM7')
    ap.add_argument('-b', '--baud', type=int, default=115200)
    ap.add_argument('--selftest', action='store_true',
                    help='host-side round trip without a board')
    ap.add_argument('--noshow', action='store_true',
                    help='save png/csv but do not open a plot window')
    ap.add_argument('--csv', metavar='PATH',
                    help='plot an existing captured CSV instead of the serial port')
    ap.add_argument('--err', type=int, default=None,
                    help='with --csv: annotate this ERR value in the title')
    ap.add_argument('--output-dir', help='directory for captured CSV and plot')
    args = ap.parse_args()

    if args.selftest:
        return _selftest()

    if args.csv:
        pairs = []
        with open(args.csv, encoding='ascii') as f:
            next(f, None)
            for line in f:
                parts = line.strip().split(',')
                if len(parts) >= 3:
                    pairs.append((int(parts[1]), int(parts[2])))
        if not pairs:
            raise RuntimeError('no rows in %s' % args.csv)
        meta = {} if args.err is None else {'err': args.err}
        plot_and_save(pairs, meta, port='CSV', show=not args.noshow,
                      outdir=args.output_dir)
        return 0

    if not args.port:
        print('usage: python tools/plot_serial_wave.py COMx [-b baud]')
        print('available ports:')
        for p in serial.tools.list_ports.comports():
            print('  %-8s %s' % (p.device, p.description))
        return 2

    meta, pairs = read_wave(args.port, args.baud)
    if not pairs:
        raise RuntimeError('no sample lines received')
    plot_and_save(pairs, meta, args.port, show=not args.noshow,
                  outdir=args.output_dir)
    return 0


if __name__ == '__main__':
    sys.exit(main())
