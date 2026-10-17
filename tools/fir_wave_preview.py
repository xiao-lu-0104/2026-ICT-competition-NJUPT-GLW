# -*- coding: utf-8 -*-
"""方波 -> FIR 基频正弦：上位机预览（位精确 Q1.15 模型，与 RTL 逐位一致）

用途：为板级"串口打波"演示预选方波参数（周期/幅度），并生成预期波形图。
运行：python tools/fir_wave_preview.py
输出：doc/报告/PPT示意图/wave_demo_preview.png + 控制台统计
"""
import os
import sys
import math

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fir_golden import design_lowpass, rne_shift, clamp16, TAPS, SCALE, NMAX

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
plt.rcParams["font.sans-serif"] = ["Microsoft YaHei"]
plt.rcParams["axes.unicode_minus"] = False

NAVY = "#1F3B63"
DGREEN = "#0E7C4A"
GRAY = "#617087"

# 82 抽头对称折叠系数（与 RTL 相同的 Q1.15 字典）
cq = [clamp16(round(v * SCALE)) for v in design_lowpass()]
hf = [cq[min(j, TAPS - 1 - j)] for j in range(TAPS)]


def fir_fixed(x):
    """精确整数累加 + 单次四舍六入五成双 >>15 + 饱和（与 fixed_round_shift_saturate 一致）"""
    y = []
    for n in range(len(x)):
        acc = 0
        for j in range(TAPS):
            if n - j >= 0:
                acc += hf[j] * x[n - j]
        r = rne_shift(abs(acc), 15)
        r = min(r, 32767 if acc >= 0 else 32768)
        y.append(r if acc >= 0 else -r)
    return y


def mag_phase(y, f, n0, L):
    re = sum(y[n] * math.cos(2 * math.pi * f * n) for n in range(n0, n0 + L))
    im = sum(y[n] * math.sin(2 * math.pi * f * n) for n in range(n0, n0 + L))
    return 2.0 / L * math.hypot(re, im), math.atan2(-im, re)


def square(P, A):
    return [A if (n // (P // 2)) % 2 == 0 else -A for n in range(NMAX)]


A = 16000
print("候选周期（幅度 %d）→ 输出稳态谐波：" % A)
results = {}
for P in (10, 12, 14, 16):
    y = fir_fixed(square(P, A))
    n0 = ((82 + P - 1) // P) * P          # 跳过 82 抽头瞬态，且对齐整周期
    L = ((NMAX - n0) // P) * P
    m1, _ = mag_phase(y, 1.0 / P, n0, L)
    m3, _ = mag_phase(y, 3.0 / P, n0, L)
    m5, _ = mag_phase(y, 5.0 / P, n0, L)
    d3 = 20 * math.log10(max(m3, 1e-9) / m1)
    pk = max(abs(v) for v in y)
    results[P] = (m1, m3, m5, d3, pk)
    print("  P=%2d  f0=%.4f fs  1st=%7.0f  3rd=%7.1f  5th=%6.1f  "
          "3rd衰减=%6.1f dB  峰值=%5d" % (P, 1.0 / P, m1, m3, m5, d3, pk))

P = 12
x = square(P, A)
y = fir_fixed(x)
m1, m3, m5, d3, pk = results[P]
print("选定 P=%d：输出峰值 %d（满量程 32767，无饱和）" % (P, pk))

n = list(range(NMAX))
fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(9.6, 5.6), sharex=True)
fig.subplots_adjust(hspace=0.32, left=0.09, right=0.985, top=0.90, bottom=0.09)

ax1.plot(n, x, color=NAVY, lw=1.6)
ax1.set_ylabel("输入")
ax1.set_title("输入：方波  ±%d，周期 %d 采样（f0 = 1/%d = %.4f fs）" % (A, P, P, 1.0 / P),
              color=NAVY, fontsize=11)
ax1.grid(True, color="#D5DDE7", lw=0.5)
ax1.set_ylim(-24000, 24000)

n0 = ((82 + P - 1) // P) * P
L = ((NMAX - n0) // P) * P
m1b, th = mag_phase(y, 1.0 / P, n0, L)
print("输出基频相位（稳态窗） = %.1f 度  （理论 +150.0 度 = 方波基频 −75° − 群延迟 135°）"
      % ((math.degrees(th) + 180) % 360 - 180))
ideal = [m1b * math.cos(2 * math.pi * t / P + th) for t in range(80, NMAX)]
ax2.plot(n, y, color=DGREEN, lw=1.8, label="FIR 硬件输出（模型逐位预测）")
ax2.plot(range(80, NMAX), ideal, color=GRAY, lw=1.0, ls="--",
         label="基频正弦参考（含 40.5 采样延迟）")
ax2.set_ylabel("输出")
ax2.set_xlabel("采样点 n")
ax2.set_title("输出：只剩基频正弦（3 次谐波衰减 %.1f dB；线性相位群延迟 40.5 采样）" % d3,
              color=DGREEN, fontsize=11)
ax2.grid(True, color="#D5DDE7", lw=0.5)
ax2.set_ylim(-24000, 24000)
ax2.legend(loc="upper right", fontsize=9, framealpha=0.9)

base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(base, "doc", "报告", "PPT示意图", "wave_demo_preview.png")
fig.savefig(out, dpi=240)
print("saved:", out)
