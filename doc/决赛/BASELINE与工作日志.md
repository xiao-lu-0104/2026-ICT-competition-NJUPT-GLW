# BASELINE 与工作日志

最后更新：2026-11-17。用途：新 AI、新会话和队友从本文件恢复项目状态；**先读本文件，再读 [优化计划勾选表与实施交接](优化计划勾选表与实施交接.md)**。后续工作在本文件末尾追加日志，更新当前基线摘要，历史记录不删除。


最新进度入口（2026-11-16 复核）：已上板产物为 `logs/board128_build_P04/soc_board128.bit`，包含 P01/P02/P04，资源 12189 LUT / 7831 FF / 18 RAMB36 / 167 DSP，WNS/WHS +0.044/+0.044 ns；最新板测见 §4.2、L012。下文 §2 与 §5 的 B128-N504 表保留为上一轮基线。P05 仍未验收，当前工作区代码不能直接视为该已上板 bit 的源码快照。下一步与本次审查纠正见 L013。

## 提交硬截止与冻结规则（用户明确要求，2026-11-16）

- **2026-11-26：提交所有作品。**具体上传截止时刻以赛方通知为准，不默认可拖到当日午夜。
- **2026-11-24：必须完成全部拟交付优化、最终硬件和软件并冻结。**25–26 日预留约两天整理报告、PPT、演示视频、核对产物及提交。
- 25–26 日不继续开发新架构/外设；只处理影响交付的必要修复，修复仍需回归并同步更新所有材料与产物哈希。
- 候选优化并非必须全部实现：到冻结点仍未验收的 FFA/调度/提频等保留为实验，不进入正式镜像。完整可用演示优先于未验证资源收益。
- 建议里程碑（执行建议）：16–18 日修 P05 装载/使能及调度正确性，同时确认音频模块/引脚/时钟并采购；19–21 日完成音频旁路→FIR/模式切换与展示；22–23 日整机回归、性能/资源/CDC证据、预录视频；24 日最终验收冻结。新架构实验建议最迟20日决定是否合入，给布线和回归留时间。
- 报告提纲、PPT骨架、截图和录制脚本可以现在开始；25–26 日完成最终数据替换和成片，不把全部材料从零拖到最后两天。

采购/音频接入详见 [音频演示采购与截止安排](音频演示采购与截止安排.md)。

## 1. 当前结论与任务边界

SoC 决赛主线：四路 FIR + 128 位数据面，优先性能，然后不降吞吐的面积优化及演示。性能 40 分（四项各 10）、资源 20、架构创新 20、答辩 20；未知其他队伍结果，不能推算排名分数。功耗没有单独评分项，但可补充创新/应用证据。

用户已明确不同意为面积切成双路。保留四路，不再使用“两路可接近四路吞吐”的旧推断。指定 Cortex-M0 源码不修改、不再分发；本地许可文件位于 `src/m0-Kernel/`，不在 Git 中。

本次用户要求把计划逐项勾选、给未完成任务写实现思路、建立统一交接日志并评估板上数据。本次只更新文档和归档，不开始新的优化代码。后续用户打算让另一个 AI 编码，建议先执行计划 P01。

## 2. 当前已上板基线：B128-N504

| 项目 | 当前值 / 对应文件 |
|---|---|
| 工作目录 / shell | `E:\ICT` / PowerShell |
| FPGA 板 | QMTECH 悟空 V1，XC7A100T-FGG676-2 |
| 工具 | Vivado 2022.2，`D:\Xilinx\Vivado\2022.2\bin`；固件 `arm-none-eabi-gcc` |
| 输入 / CPU / 数据域 | 50 MHz / 70.270270 MHz（固件常数 70270270 Hz）/ 130 MHz |
| 基线 bit | `logs/board128_build_native504_patch/soc_board128.bit` |
| bit SHA-256 | `ee15af5f5530d4897663f3b48b4a3449fa0ee9874aece07cd24629522c195b07` |
| 物理实现 | `logs/board128_build_native504_patch/impl.dcp`；由首轮 v3 布线结果仅更新固件 INIT |
| 正常板用固件 | `logs/firmware_native504/fw.bin`，7880 B |
| 固件 SHA-256 | `b9e37f62f4b4692798c5789222c74394c6f8f7bd02be82e289adee09e4bca010` |
| 固件构建源码指纹 | `logs/firmware_native504_check/build.json`；确认重编译字节一致 |
| 硬件等价与初值读回 | `logs/board128_build_native504_patch/firmware_audit.json`；26 个硬件输入指纹、16 个 RAM bank、248 个 INIT 属性变化 |
| 数据面 / 核 | DMA/SRAM/FIR AXI 128 位，CPU/控制 32 位；四路 16 位 FIR，82 taps，41 对称系数 |
| SRAM | 64 KB，4096×128，仍为 16 RAMB36；额外 2 RAMB36 用于 FIR 输出银行 |
| 流演示 | 4×504 样本，1008 B/块，输入输出页双缓冲，CONT 保留历史 |
| 布线后资源 | LUT 11701，FF 7099，RAMB36 18，DSP 167（FIR 164） |
| 时序 | WNS +0.000 ns、WHS +0.036 ns；setup/hold/pulse-width 失败端点为 0；CPU WNS +0.101 ns |
| DRC / CDC | 0 Errors、41 Warnings、120 Advisories；CDC 未关闭，不能宣称 CDC clean |

本次串口标识 `n=504`、`PERF cpu_hz=70270270` 与上述镜像一致；板上反馈并未提供设备读回 bit 哈希，因此“已上板”依据为用户按上一轮镜像指导操作的反馈，不是独立 JTAG 校验。

当前最重要限制：数据域时序刚过线；复位/IRQ/格雷码约束及 FIFO 跨域数据需继续审查；没有硬件性能计数器；新版 w / A-U-Z 已获用户确认通过（未附完整日志）；没有功耗测量、CPU 提频、实时 I²S。新增板测通过并不改变原有仿真日志中 UART 阶段未完成的事实。

## 3. 三种性能口径，禁止混用

1. **FIR 核/流接口**：四路输入和输出各为 64 bit，AXI R/W 可并发。既有 RTL 测试 CONT N=256 为 76 数据域周期，约 3.37 samples/cycle；独立首块为 121 周期。该核级结果没有因为软件整拍优化而更新，尚未由板上硬件计数器独立复测。
2. **单次 DMA 拷贝**：读、写同批载荷并行，载荷字节只计一次。128 位 @130 MHz 理论拷贝带宽 2080 MB/s。16 KB 内存路径仿真 1041 周期、约 2046 MB/s，为首 AR→末 B 引擎窗口，非板上软件提交窗口。
3. **完整内存链路**：当前六通道配置共用一个 DMA 引擎；搬入 SRAM→FIR 与搬出 FIR→SRAM 是两笔任务，不能同时当作两个引擎。每个 16 位样本两次拷贝，各方向累计 4 B/样本；忽略控制和计算时 128 位单引擎搬运上界为 4 samples/cycle。STREAM 和 p 仍有 CPU 调度/配置/轮询，不能套用核峰值。

`p` 的 FIR RETRIGGER 是同一已预装块反复 CONT，窗口含 CPU START/轮询，不做每块 DMA；其 PASS 检查运行完成，不代表该测速循环的每个输出都与 golden 比较。N=256 E2E 则包含打包、DMA、FIR、golden 检查，排除 UART。STREAM 的 err=0 是重叠调度与严格串行 CONT 路径逐位一致，不是两个独立数学模型。

## 4. 最新用户板上原始记录（2026-11-15 归档）

来源：本会话用户粘贴。只规范化空行及 HTML `&#x20;` 为普通空格，未修改数值。采集具体时刻/温度/电压、重复次数未给出，不编造误差条。

```text
Hello
FIR N=64 err=0
FIR N=128 err=0
FIR N=256 err=0
FIR DEMO PASS
STREAM cyc=3858 perblk=964 n=504
STREAM err=0
STREAM PASS
p
PERF cpu_hz=70270270
PERF DMA 8192B (config+copy+poll; verify excluded):
  BURST1 (single)  cyc=1059 MBps=543 PASS
  BURST4           cyc=658 MBps=874 PASS
  BURST8           cyc=585 MBps=984 PASS
  BURST16|LONG     cyc=485 MBps=1186 PASS
PERF FIR RETRIGGER 504x100 (CPU start/poll included):
  cpu_cycles=19146
  MSa_per_s=184
FIR RETRIGGER PASS
PERF FIR N=256 (pack+DMA+check; UART excluded):
  cpu_cycles=53969
  kSa_per_s=333
FIR E2E PASS
PERF DONE
e
FAULT RUN1: golden coefficients:
FIR N=256 err=0
FAULT RUN2: coeff[20] ^= 0x1000 (deliberate corruption):
FIR N=256 err=5077
  (err above MUST be non-zero: the self-check is REAL)
FAULT RUN3: restored:
FIR N=256 err=0
FAULT DEMO DONE
```

## 4.2 合并位流板测原始记录（2026-11-16，用户提供，数字未修改）

产物：`logs/board128_build_P04/soc_board128.bit`（SHA-256 `AA4980AF…BFF7`，WNS +0.044/WHS +0.044）+ `logs/firmware_P01/fw128.mem`（8092 B，SHA-256 `A435E848…39A5`）。用户确认：下面多组 `p` 之间**按了复位键**（重复复位后重新跑 p）。

启动 + 演示：

```text
Hello
FIR N=64  err=0
FIR N=128 err=0
FIR N=256 err=0
FIR DEMO PASS
STREAM cyc=3687 perblk=921 n=504
STREAM err=0
STREAM PASS
```

`k`（P01 硬件计数器，新建寄存器窗口）：

```text
CTR: 8KB copy then FIR N=256
  CTR copy cyc=484 MBps=1189 PASS
DMA v=513 c=528 rb=8192 wb=8192 rw=2 ww=0 bst=2
DMA PASS
FIR v=513 c=73 run=72 in=64 out=64 iw=0 ob=0 bl=256
FIR PASS
```

`e`（故障注入，含两次系数重载）：

```text
FAULT RUN1: golden coefficients:      FIR N=256 err=0
FAULT RUN2: coeff[20]^=0x1000:        FIR N=256 err=5077
FAULT RUN3: restored:                 FIR N=256 err=0
FAULT DEMO DONE
```

回显：`A` → `A`。

`p` × 10（每次之间按复位；cpu_hz=70270270 恒定）：

```text
BURST1        1057 1054 1058 1059 1056 1059 1054 1058 1059 1057  cyc
BURST4         659  657  659  657  659  659  657  659  657  659  cyc
BURST8         585  585  586  586  585  584  585  585  584  584  cyc
BURST16|LONG   485  484  488  486  484  486  488  486  486  485  cyc
RETRIGGER    19019 19020 19020 19023 19020 19020 19020 19020 19020 19020  cpu_cycles
E2E N=256    53907 53920 53920 53933 53940 53940 53940 53937 53934 53920  cpu_cycles
```

全部 `PASS`，无 `FAIL`/`TIMEOUT`。

## 5. 最新板测评估

按构建名义频率 70270270 Hz 重算，显示软件采用 kHz 中间量和整数截断，因此打印值略小于下表：

| 测试 | 原始 CPU 周期 | 时间 | 重算速率 | 结果及解释 |
|---|---:|---:|---:|---|
| STREAM 4×504 | 3858 | 54.902 μs | 36.720 MSa/s | err=0；每块平均 964.5 周期，打印 964 为整数截断 |
| DMA 8 KB BURST1 | 1059 | 15.070 μs | 543.583 MB/s | 源/目的/保护区校验 PASS |
| DMA 8 KB BURST4 | 658 | 9.364 μs | 874.854 MB/s | 同上 |
| DMA 8 KB BURST8 | 585 | 8.325 μs | 984.024 MB/s | 同上 |
| DMA 8 KB LONG | 485 | 6.902 μs | 1186.916 MB/s | 同上；当前可信板上驱动级 DMA 基线 |
| FIR RETRIGGER 504×100 | 19146 | 272.462 μs | 184.980 MSa/s | CPU 驱动连续重启，不是核峰值；平均 2.725 μs/块 |
| FIR N=256 E2E | 53969 | 768.020 μs | 333.324 kSa/s | golden 校验通过，包含打包/比较而无 UART |

**功能结论**：启动三长度 golden、STREAM、一轮四模式完整 8 KB 数据拷贝、新版性能流程、系数故障检测和恢复均通过。5077 是故意破坏系数的预期误差，恢复 0 才是正确结束。用户随后确认新版 w 和 A/U/Z 回显也正常，因输出较长未粘贴日志；两项按用户确认通过登记，不虚构逐行输出。

**STREAM 对比**：上一轮板上为 4×508 / 3961 周期，本轮为 4×504 / 3858 周期。吞吐比为 `(2016/3858)/(2032/3961)-1 = +1.861%`，不能只按周期减少 2.60% 宣称等量工作加速。该对比反映整版软件/块长变化，不能把全部收益归因于位宽（两次板上都是 128 位），也不能隔离出仅块长对齐的效果。相同编译选项的仿真 504/508 对照约 +4.02%；板测没有复现同一提升幅度。新版 STREAM 板上周期比同版仿真 3815 多约 1.13%，原因尚未定位，不能擅自归因为温度或硬件不稳定。

**DMA 对比**：同一新版中 LONG 比 BURST1 快 `1059/485≈2.184` 倍，长突发收益明确。1186.916 MB/s 是理论 2080 MB/s 的约 57.06%，但这个比例是驱动窗口的有效利用率，包含配置/轮询/互连与 CPU SRAM 访问竞争，不能当作纯引擎效率。约 2.046 GB/s 仍只是 16 KB 仿真引擎窗口的结果。旧版 1235 MB/s 用了重叠区域、未校验及不同时间基准，不能据此认定新版比旧版退步，更不能声称板上已经达到 2 GB/s。

**重触发/E2E 对比**：旧板测 508×100 / 24705 周期，新为 504×100 / 19146；按相同名义频率与真实样本数换算，调用速率增加约 28.02%，但 LTO、代码路径和块长均变，不能归因于 FIR 核改快。旧 183 kSa/s E2E 含 UART，新 333 kSa/s 排除 UART，不能写成同口径约 1.82 倍硬件加速。本次仍无 CPU MHz 提升、面积下降或功耗降低的新证据。

**下一步判断**：先做数据域计数器，把引擎时间、CPU 提交时间与块间空洞分开。随后优先自动块调度、CPU 控制/取指开销；纯 DMA 长突发仿真已经接近满拍，盲目扩大 FIFO 或 outstanding 不一定是首要收益点。系数保留主要改善独立块启动，不能承诺显著改善已用 CONT 的 STREAM。

## 6. 文件导航和接口约束

| 范围 | 入口与注意点 |
|---|---|
| DMA | `src/axi/dma6.v`：六配置共享引擎，NEXT_CH/外部事件原有；P_PREFILL_BYTES 默认 128 B（≥64 位） |
| 宽位互连 | `src/axi/axi_merge64.v`、`axi_sram_ctrl.v`、`src/soc/soc_top_dual64.v`、`soc_top_board64.v` |
| FIR 包壳 | `src/axi/fir_wrap.v`：偶/奇银行、页选择、块状态机、窄访问 lane、停顿读保持 |
| 四路数学核 | `src/fir/filt_fir_fixed_core_quad.v`，上层 `filt_fir.v`，乘加 `fir_dsp.v` |
| 时钟/约束 | 构建选择 `src/soc/clk_gen_dual64_130.v`，板级 `constraints/soc_top_board64.xdc`；不能只看 wrapper 默认 126 MHz 注释 |
| CDC | `src/axi/async_fifo.v`、`axi_async_bridge.v`、顶层 IRQ 同步、board 复位 |
| 软件 | `src/firmware/main.c`、`platform_config.h`、`fir_hw/fir_demo.c`、`fir_stream.c`、`dma_hw/` |
| 原始评估与首轮证据 | [优化评估与实施路线](优化评估与实施路线.md)、[128位数据面首轮实现与验证](128位数据面首轮实现与验证.md) |
| 第二轮过程 | [第二轮软件优化与板上记录](第二轮软件优化与板上记录.md) |

寄存器：FIR `0x40000000`，CTRL/STATUS/TAPNUM/BLEN 为 +0/+4/+8/+0xC，系数 +0x100；输入页 0/1 `0x40000400/0x40002400`，输出页 0/1 `0x40000800/0x40002800`。BLEN 9 位，不可表达 512；当前正式块长 504。DMA `0x40001000`，通道基址 +0x100+ch×0x20。UART `0x40010000`。新增计数寄存器前检查地址译码别名，不覆盖既有寄存器。

固定 SRAM 使用（不同命令复用区间，当前命令串行）：程序/静态区必须低于 `0x2000`，`0x2000` 为仿真打印区；STREAM 输入 `0x4000`、输出 `0x6000`、串行参照 `0x9000`；p 源 `0x6000..0x7FFF`、目的 `0xA000..0xBFFF`，前后另有 16 B 保护区；重触发 scratch `0xC000`；w 输入/输出 `0xC000/0xC400`；栈顶 `0x10000` 向下增长。添加大数组、描述符、缓存或音频缓冲时必须重新分配并验证不重叠，不能直接复用成并发任务。

128 位 DMA 仅当 src/dst/len 全 16 B 对齐时整拍；否则整描述符回退到 8 B 或 4 B，不是“宽主体+窄尾部”。508 样本 1016 B 会回退，504 样本 1008 B 可整拍。

## 7. 可复现命令与产物保护

所有命令在 `E:\ICT` 执行；新任务用新的 RunTag/OutDir，不覆盖当前基线目录。

```powershell
# 只核对既有第二轮证据，不启动长仿真：
python tools/summarize_native504.py
python tools/test_firmware_patch_guard.py

# 正常新固件（包含 p/w/e/UART，不是 perf-only 仿真固件）：
./tools/build_firmware.ps1 -OutDir logs/firmware_TASK -CpuHz 70270270 -StreamSamples 504

# 宽位 RTL 回归；system 包含 UART 物理时延，CPU 全系统可能很慢：
./tools/regress_wide.ps1 -Suite memory -RunTag TASK
./tools/regress_wide.ps1 -Suite fir -RunTag TASK
./tools/regress_wide.ps1 -Suite system -RunTag TASK -FirmwareMem logs/firmware_TASK/fw.mem -StreamSamples 504

# 全部四种 burst 的短块性能路径 + 8KB 负例分别测试：
./tools/build_firmware.ps1 -OutDir logs/perf_short_TASK -PerfTest -PerfBytes 512
./tools/regress_wide.ps1 -Suite perf -CaseFilter '^perf(64|128)$' -RunTag TASK_short -FirmwareMem logs/perf_short_TASK/fw.mem
./tools/build_firmware.ps1 -OutDir logs/perf8k_TASK -PerfTest
./tools/regress_wide.ps1 -Suite perf -CaseFilter '^perf128_corrupt$' -RunTag TASK_corrupt -FirmwareMem logs/perf8k_TASK/fw.mem

# RTL 改动后的新实现：
& 'D:\Xilinx\Vivado\2022.2\bin\vivado.bat' -mode batch -nojournal -log E:/ICT/logs/board_TASK.log -source E:/ICT/tools/build_board_wide.tcl -tclargs 128 bit TASK logs/firmware_TASK/fw128.mem 2
git diff --check
```

硬件实现输出 `logs/board128_build_TASK/`。默认源码中原固件生成物仍是旧版，不能凭文件名相似就拿来上板。`-PerfTest` 固件禁用物理 UART/启动演示，仅用于专用测试，不交付用户。

`-ReuseSnapshot` 只允许编译输入指纹一致；RTL/TB 改动后须重编译。调用 XSim 的 `fw=...` 等参数需通过脚本响应文件，Windows bat CALL 会分割等号。

`tools/patch_board_firmware.tcl` 是本轮固定输入路径的固件初值更新脚本，不是通用新硬件构建工具。它依赖旧/新综合网表、旧布线 DCP 与当前固件；改 RTL/约束时必须完整实现，不能绕过检查只替换 bit。后续软件更新如复用该流程，先适配并审查路径与指纹再执行。

Git 状态：此前所有优化修改仍在工作区，尚未创建本轮提交；不要 reset/clean，不要覆盖其他 AI 的工作。`logs/`、二进制、DCP 和许可 CPU 源码被忽略，Git clone 不含完整可运行环境；交接时单独保存被许可允许的基线产物。此时没有由本次文档任务启动的后台 Vivado/XSim。

## 8. 证据索引与未通过事项

- 首轮 RTL 最终 19 用例：`logs/wide_regression/final_validation.json`，9 memory + 8 FIR + 2 system（旧正常固件，含 UART/IRQ）。不能当成新版全部系统测试。
- 第二轮三组完整 CPU 系统日志：`system_native504v2_64`、`system_native504v2_128`、`system_compare508`，位于 `logs/wide_regression/`；FIR/STREAM 完成，后续 UART 未完成，**没有整项 ALL PASS**。
- 第二轮 `perf_final504` / `perf_final504_64`：512 B 各四 burst + FIR 重触发/E2E 完成，ALL PASS；`perf_final504_corrupt`：8 KB 故意破坏后无有效带宽、PERF ABORT，负例 ALL PASS。
- 第二轮汇总：`logs/wide_regression/native504_validation.json`；该 JSON 是仿真/构建证据检查，不含本次新增用户板测，板测以本文件 §4 为源。
- 固件保护器 4 负例：`logs/firmware_patch_guard.log`；LUT INIT、固件位、RAM 配置、硬件指纹变化均被拒绝。
- `logs/board128_build_native504_v2/` 的重新布局布线 route WNS 曾为 −0.221 ns，后续被中断，没有成功新 bit。不要误用此目录替代 `_patch`。
- 当前 bit 的 `impl_timing.rpt` / `impl_util.rpt` / `package_drc.rpt` / `cdc.rpt` 均在 `logs/board128_build_native504_patch/`。
- 用户本次四种 8 KB 正例补齐了**板上**验收，不会把历史未完成的 8 KB 长仿真改成 ALL PASS。

## 9. 工作日志（持续追加）

### L001｜初始评估与决策（2026-11-03 记录）

审查旧 64 位板级 DCP：LUT 11431、FF 7031、RAMB36 16、DSP 167；数据域 WNS −0.145 ns，47 个失败端点，CPU 约 70.27 MHz。定位 DMA→合并器→FIR 输入及 burst 计算路径，CDC/复位/IRQ 风险。确认性能优先，撤回双路主线建议，保持四路。形成优化评估路线及音频候选方向。

### L002｜首轮 128 位数据面（2026-11-04 归档）

完成 DMA/SRAM/合并器/顶层通用位宽、FIR 128 位双银行、窄传输 lane、4 KB 边界与握手保持；预填充改按字节，下一突发准备与所有权寄存。修复源读错后已承诺 W 突发收尾，以及写错后在途 R 排空恢复。32/64 位兼容回归保留。19 组回归通过，16 KB 纯搬运 64 位 2081→128 位 1041 数据域周期。首轮 v3 当前约束下签核，资源 11701/7099/18/167；未完成 CDC 审查。

### L003｜首轮板测（前序用户反馈，本次回溯归档）

FIR 64/128/256 err=0；STREAM 4×508 cyc=3961，err=0；w 256 样本方波 WAVE ERR=0，稳态约 ±20605；e 正常 0→破坏 5077→恢复 0。旧 p DMA 周期 1049/603/543/464、打印 546/950/1056/1235 MB/s；旧重触发 508×100 / 24705、143 MSa/s；旧 E2E 97649、183 kSa/s。发现旧 p 重叠区、无数据校验、70 MHz 常数及 E2E 含串口，不用其 DMA 数字作最终成绩。

### L004｜第二轮软件优化（2026-11-04 起）

504 样本/1008 B 整拍，参数化长度；默认固件 LTO/gc-sections，DMA 回读缓冲 volatile，镜像 7880 B，链接 ASSERT 不越 0x2000。p 改成非重叠 8 KB 区、初始化/反码目的/源目的与边界校验、错误中止/超时、统一 70270270 Hz、UART 从 E2E 窗口移出，重触发用 504×100。旧 src/firmware 生成物及旧 bit 保留。专用短块及负例用不同编译参数明确标识。

### L005｜中断、恢复与镜像收尾（工具日志 2026-11-05；2026-11-15 核对）

全系统 CPU 仿真和 P&R 曾受会话中断，未完成不计通过；没有终止用户 GUI。第二轮重新 route 曾 −0.221 ns，未产出签核 bit。改用经网表连接/参数一致性及 26 输入指纹验证的固件初值更新；重建 16 bank 内新旧固件、原始 routed RAM 配置核对、248 INIT 修改读回，保留 v3 放置布线。bitgen 成功，重新 STA/DRC 通过且保留 CDC 风险。四组破坏用例验证保护器拒绝不一致输入。

两组 512 B 性能完整 CPU 仿真与 8 KB 错误拒绝通过；三组正常系统完成 STREAM，64/504=4002、128/504=3815、128/508=4000 周期，后续 UART 日志未完成。同 N 数据面对比约 +4.90%，128 位块长对比归一化约 +4.02%，都只是仿真。固件重编译及 32/64/128 初值还原比对一致。增加证据汇总脚本，生成当前 bit 并给出上板步骤。

### L006｜本次新版板测与文档交接（2026-11-15）

接收本文件 §4 的完整用户反馈：STREAM 3858，四种 8 KB DMA 全 PASS，LONG 485 周期，重触发 19146，E2E 53969，e 恢复 0。以此建立 B128-N504 板上基线。新版 w/A-U-Z 及多轮波动还未提供。重算速率、窗口和新旧可比性，建立本 baseline、逐项勾选表与编码方案；更新原路线及第二轮记录。没有修改优化 RTL/固件或重新生成 bit，没有创建 Git 提交。

### L007｜补充演示验收确认（2026-11-15）

用户明确确认新版 w 与 A/U/Z 均无问题，仅因内容较长未提供截图/完整输出。更新当前功能验收状态并将两项勾选完成，证据类型为用户确认，不是本地原始日志复核。历史仿真 UART 未完成状态保持；多次复位及重复 p 波动测试仍待记录。未改 RTL/固件或镜像。

### L008｜P01 数据域硬件计数器与冻结快照（2026-11-15）

目标与起点基线：执行勾选表 P01。起点为 B128-N504（bit ee15af5f…b07，fw 7880 B b9e37f62…010）。只加观测，不改数据通路语义，不改 M0 核 RTL。

改动文件与实际行为：

- `src/axi/dma6.v`：数据域计数器（grant→done/err 窗口）：`pc_cyc`（被授予通道 busy 拍）、`pc_rb`（成功 R 响应字节＝AxSIZE 之和）、`pc_wb`（W 握手 WSTRB 置位数，零 strobe 排空自动不计）、`pc_rw`/`pc_ww`（VALID&&!READY 拍，AR/R 与 AW/W 分开）、`pc_bst`（接受 AR 突发数）。grant 清零，done/err 冻结进快照。寄存器窗口 0x4000_1200..0x121F：+0x00 VER=0x0000_0201，+0x04 CYC，+0x08 RBYTES，+0x0C WBYTES，+0x10 RWAIT，+0x14 WWAIT，+0x18 BURSTS，+0x1C SNAP（WO bit0 立即冻结）。读译码在通道分支之前插入 [11:8]==2；此前读 0x12xx 会误落通道别名（未定义），现在有明确含义。
- `src/axi/fir_wrap.v`：块级计数器 `fc_cyc`/`fc_run`/`fc_inw`/`fc_outw`（feed_fire、out_fire 次数）/`fc_iw`（输入 VALID&&!READY）/`fc_ob`（输出 VALID&&!READY）/`fc_blen`（启动时 BLEN 快照）。寄存器 +0x18 SNAP（WO）、+0x1C VER=0x201、+0x20 CYC、+0x24 RUN、+0x28 INW、+0x2C OUTW、+0x30 INWAIT、+0x34 OUTBP、+0x38 BLEN；原 0/1/3 偏移不变。
- `src/firmware/dma_hw/dma_regs.h`、`fir_hw/fir_regs.h`：新增宏。
- `src/firmware/main.c`：新增 'k'（8 KB LONG 搬运 + FIR N=256，打印两套冻结快照并判定）；帮助文本更新。为守住 0x2000：ctr_demo 用紧凑拼接字符串；方波输入改按公式生成（`(n%12)<6 ? 16000 : -16000`，与原 256 点表逐点相同），仅保留 golden `fir_wave_expect` 表。镜像 8092 B（余量 100 B）。
- `src/sim/tb_dma_wide.v`：TEST15（1024 B 长突发后快照 rb=wb=1024、bst≥1、cyc>0、二次读冻结）、TEST16（非法配置错误时快照 0 字节 + err）。
- `src/sim/tb_fir128_dma.v`：结尾断言 FIR 快照 ver/blen=16/inw=outw=4/cyc>0/run≤cyc/二次读冻结。

设计决定 / 语义：计数器在 130 MHz 数据域对真实 AXI 握手取样；快照只在 done/err 或显式 SNAP 写更新，CPU 永远读冻结值，避免中途读到撕裂值。计数窗口按 busy 拍近似，首末拍 ±1 周期不承诺。R 字节只认成功响应（SLVERR 不计入成功带宽），W 字节按 strobe，错误任务不产生虚假带宽。

运行命令、RunTag：

- `./tools/regress_wide.ps1 -Suite memory -RunTag P01full` → 9 用例全过（sram…wide128_stall）；`-Suite fir -RunTag P01full` → 8 用例全过。
- 关键输出：wide128 16 KB [BW] 1041 周期（2046 MB/s@130M，与基线一致）；P01 1024 B 抓取 cyc=77 rb=1024 wb=1024 bst=1；stall 用例 wwait=443；非法配置快照 rb=wb=0；FIR 快照 cyc=12 run=12 inw=outw=4 blen=16（N=16，4 样本/拍）。
- 固件：`./tools/build_firmware.ps1 -OutDir logs/firmware_P01 -CpuHz 70270270 -StreamSamples 504` → 8092 B / 506×128 位字。
- 板级：`vivado -mode batch -source tools/build_board_wide.tcl -tclargs 128 bit P01 logs/firmware_P01/fw128.mem 2` 已启动，输出 `logs/board128_build_P01/`。

验证范围与未验证项：仿真覆盖计数器正常/错误/背压/停拍路径与既有 17 用例回归；CDC 与分域复位仍未修（P02）；板上 'k' 输出、多次复位稳定性（P00b）未测；本次不承诺 WNS/DRC 变化。固件输入波表改公式后建议随 'k' 一并复测 'w'。

资源/时序（P01 位流 `logs/board128_build_P01/`）：LUT 12136 / FF 7768 / RAMB36 18 / DSP 167（基线 11701/7099/18/167；增量主要是 phys_opt 为压时序做的复制与计数器本身）；route 后 WNS +0.002 ns、WHS +0.066 ns、0 失败端点，bitgen 成功（DRC 0 error / 40 warning / 120 advisory，CDC 分类与基线相同：clkout1→clkout0 7 unsafe —— 该位流尚不含 P02）。bit SHA-256 `19888F33…C54A`。

对比：数据通路行为与基线一致（全部原用例通过），仅新增只读观测。板上证据到位前 P01 只记"代码+仿真完成，待上板"。

下一步：用户烧写 `logs/board128_build_P01/soc_board128.bit` + 固件，串口发 'k' 回贴原文；随后 P00b（多次复位/重复 p）与 P02。

### L009｜P02 CDC / IRQ / 分域复位与约束审查（2026-11-15）

目标与起点基线：P01 完成后的数据面（计数器已入）。本任务不改协议行为，只消除跨域结构隐患。

改动文件与实际行为：

- `src/axi/dma6.v`：IRQ 在数据域寄存一拍再输出（`irq_q`），消除 CPU 域 2FF 采样组合网（基线 CDC 报告中 7 个 clkout1→clkout0 unsafe 的主因）；仅影响中断延时，固件仍轮询 STATUS。
- `src/soc/soc_top_dual64.v`：新增 CPU/数据域各自“异步置位、同步释放”两级复位同步器（`rst_cpu_s1/s2`、`rst_dat_s1/s2`，ASYNC_REG）；全部分实例按域接 `rst_n_cpu`/`rst_n_dat`（m0_wrap/ahb2axi/bridge.s、crossbar/merge×2/sram_ctrl/fir_wrap/dma6/axi2apb/uart/bridge.m 与 DMA 写错误跟踪 always）；IRQ 2FF 链改用 `rst_n_cpu`。
- `src/axi/async_fifo.v`：审查未改。已是 Cummings 式 gray 指针 + 2FF、满/空寄存；数据穿越依靠双口 RAM 保持至 pop，属于推荐结构。
- `src/sim/tb_dma_wide.v`：新增 TEST17：16 KB 长搬运中途拉复位 6 拍后释放，断言 busy 清零且后续 1 KB 拷贝与计数器正常；监视器在复位期间清空 expected/held 状态。

设计决定：约束保持“两个 MMCM 输出之间完整异步组”，不为异步路径加 `set_max_delay`；组内全部跨域均已过合法同步器（指针 gray+2FF、IRQ 源域寄存）。report_cdc 的 unsafe 大头是 FIFO RAM 数据通路（协议保证 pop 前稳定），属于工具结构性告警，已在答辩口径中按“同步器封装 + 数据稳定协议”解释，不用假约束消除。

命令与 RunTag：`regress_wide.ps1 -Suite memory -CaseFilter wide -RunTag P02`（3 用例 PASS，含复位中途测试）；`-Suite system -RunTag P02`：soc64 与 soc128 均 **SOC TOP ALL PASS**，STREAM cyc=3926/perblk=981（两份固件一致）。后续 `-Suite memory/-Suite fir -RunTag P04f` 共 17 用例全过。

未验证/风险：板上复位按键反复恢复与 'k' 快照待用户实测；`axi_sram_ctrl` 中驱动 RAMB 地址的控制寄存器仍用异步复位（DRC REQP-1839，37 warning 之一），理论风险是复位恰好落在写事务中可能污染存储；缓解：只在空闲/上电时按复位，后续可选改成 RAM 接口寄存器同步复位。

合并位流证据（P01+P02+P04，`logs/board128_build_P04/`）：route 后 **WNS +0.044 ns、WHS +0.044 ns、WPWS +2.716 ns，0 失败端点（49520 端点）**；LUT 12189 / FF 7831 / RAMB36 18 / DSP 167；bitgen 成功（DRC 0 error / 37 warning / 120 advisory）；bit SHA-256 `AA4980AF…BFF7`。report_cdc：**clkout1→clkout0 unsafe 由 7 降到 1**（60 safe、6 unknown），clkout0→clkout1 仍 2432（FIFO RAM 数据通路，协议保证）；剩余 1 项未逐条定位，留作 P03/后续。该位流是当前可上板的最新候选。

### L010｜P04 独立块保留系数（清历史与系数银行分离）（2026-11-15）

目标与起点基线：L009 后的数据面。目标：非 CONT 独立块不再重新 load/commit 41+1 拍系数，只清样本历史；系数一旦 dirty 必须完整 reload。

改动文件与实际行为：

- `src/fir/filt_fir_fixed_core_quad.v`：新增 `iw_hist_clr`，内部 `w_pipe_rst = iw_rst | (iw_hist_clr===1'b1)` 只清历史/输出流水/madd 级联/预和后级/累加寄存器，**保留已提交系数银行**（`r_active_bank`/`r_active_valid`/shadow 标志不受影响）；系数数组与 reload/commit 状态仍只受 `iw_rst`。`===` 使未接该端口的直接核心 TB 不受影响。
- `src/fir/filt_fir.v`：透传 `iw_hist_clr` 到 quad 分支。
- `src/axi/fir_wrap.v`：新增 `F_HCLR` 状态与 `hist_clr_r` 一拍脉冲；`coeff_dirty` 上电置 1、任何系数写置 1、commit 清除；CONT 快路径也要求 `!coeff_dirty`（修掉“运行中改系数仍用旧银行”的潜在错）；新增只读 `+0x10 COEFF_VER`、`+0x14 COEFF_DIRTY`；忙时写系数窗口返回 SLVERR（不再静默落半写 shadow）。
- `src/sim/tb_fir128_dma.v`：新增 P04 A（干净系数 → HCLR 快路径，impulse×1 输出仍全 1，ver=1 dirty=0）、P04 B（写全部系数=2 → dirty=1 → 完整 reload+commit，输出全 2，ver=2 dirty=0）。

语义定义：运行中写系数 = 拒绝（SLVERR）；CONT+dirty = 走完整 RESET→LOAD→COMMIT；首次运行必完整加载。理论收益：每独立块省 41+1 个数据域周期（约 0.32 μs），仅对非 CONT 块有效。

命令与 RunTag：`-Suite fir -CaseFilter fir128_dma -RunTag P04e` → `P04 A: coeff_ver=1 dirty=0`、`P04 B: coeff_ver=2 dirty=0`、ALL PASS；`-Suite memory/-Suite fir -RunTag P04f` 17 用例全过（含 quad_mini/quad_cont 逐位对比、fir64 重触发 121/76 拍不变）。

未验证：板上独立块/切系数/忙时写拒绝的串口证据；半写系数依赖忙时拒绝 + wrapper 固定 41 写后 commit，未做故障注入断点测试（P04 验收里的故障恢复仍待 P12 中断体系完成后补）。

合并位流证据（含 P04，`logs/board128_build_P04/`）：WNS +0.044 ns / WHS +0.044 ns，0 失败端点；LUT 12189 / FF 7831 / RAMB36 18 / DSP 167；bit SHA-256 `AA4980AF…BFF7`；CDC clkout1→clkout0 unsafe 7→1。固件仍为 `logs/firmware_P01/fw128.mem`（8092 B，P04 寄存器只读，不影函数）。

### L011｜P05 块调度器（代码完成，集成验证受阻，默认关闭）（2026-11-15）

目标与起点基线：L010 后的数据面。按勾选表先做固定 2 页/504 样本/有限块数的硬件调度，保留 CPU MMIO 兼容。

已实现：

- 新增 `src/axi/fir_sched.v`：寄存器窗口 0x4000_0300..0x031C（CTRL/STATUS/SRC/DST/STRIDE/BLEN/NBLK/DONE_BLKS），状态机 S_IDLE→LD_REQ→LD_WAIT→FIR_REQ→FIR_WAIT→ST_REQ→ST_WAIT，页每块翻转，CONT 从第 1 块起置位；错误码 0x01 配置错 / 0x10 输入搬运错 / 0x20 输出搬运错，出错停链接。
- `src/axi/dma6.v`：新增第 7 个“虚拟通道 6”，端口 `sc_req/sc_src/sc_dst/sc_len/sc_ctrl/sc_ready/sc_done/sc_err`，RR 仲裁参与、CPU 不可见、IRQ 向量仍 6 位。
- `src/axi/fir_wrap.v`：集成 `fir_sched`，新增 BLEN/start/CONT/页选择覆盖路径与 `+0x300` 读窗口；`soc_top_dual64.v` 连好 sc_* 到 dma6。
- 固件：`fir_hw/fir_sched.h` 宏；`main.c` 的 `sched_demo()`（2 块 CONT、冲激×全 1 系数、校验前 82 点=1、“SCHED PASS”），由 `build_firmware.ps1 -SchedTest` 开启（同时裁掉 e/w/k 演示以守住 0x2000，镜像 6476 B）。

验证结果与阻断：FIR 层（fir32_wrap/fir64/fir64_dma/fir128_dma）全部通过，证明调度器静默时不破坏原路径。但 **soc128 全系统仿真在 1.117 µs 即报 `SOC TOP LOCKUP (val=x)`**，同期 `mem[0]` 显示新固件入口 0x4f（旧 TB 期望 0x41 仅打印不判定）；定位线索：锁死早于 HELLO，推测调度器实例在 CPU 域/跨模块引入 X（复位同步器与 fifo 在 P02 已验证无 X，故聚焦 sch→dma 组合路径或 wrapper 新增 mux 的初始化）。尚未定位到具体网。

处置：为避免把未验证逻辑带入可交付主线，`fir_wrap` 新增参数 `P_SCHED_EN`（默认 0），调度器整体 generate 条件例化，关闭时 `sc_*` 恒 0；dma6 第 7 通道保留（无请求时不影响，memory/fir 17 用例回归全过）。重新跑 soc64/soc128 系统回确认（RunTag P05e）。

未完成：描述符链表（本就要后置）；调度器实机运行与板上证据。继续时建议先用 `tb_fir128_dma` 加 `P_SCHED_EN=1` 的 wrapper 级用例（无需 CPU）逐步驱动 sc_*，以最小范围复现 X，再回系统。

补充实验（P05f/P05g，RunTag）：给 `tb_fir128_dma` 加 `P_SCHED_EN` 参数并新增顶层 `tb_fir128_sched`（调度器例化但空闲、sc_* 留空）→ **两用例均 ALL PASS**，说明调度器“实例本身 + 空闲”不会引入 X；X 只在 dual-top 里 sc_* 连到 dma6 且跑调度器固件时出现，下一步锁定范围应放在 wrapper↔dma6 握手组合路径或调度器被真正驱动后的状态位。默认 `P_SCHED_EN=0` 的系统回归（RunTag P05e）soc64/soc128 均 **SOC TOP ALL PASS**（STREAM cyc=3926），主线未受影响。

### L012｜合并位流（P01+P02+P04）板测验收（2026-11-16）

证据来源：本文件 §4.2（用户串口截图原文）。产物 `board128_build_P04/soc_board128.bit` + `firmware_P01/fw128.mem`；用户确认 10 组 `p` 之间按了复位。

结论数据与对比（旧基线为 B128-N504 的 L006 数值）：

- **STREAM：3858 → 3687 周期**（同样本吞吐约 +4.64%，耗时 -4.43%）——按 L013 修正：不能用“每块 42.75 个 CPU 周期恰好吻合 41+1 个数据域周期”解释（42 个数据域周期在当前频率只约 22.70 个 CPU 周期，且 STREAM 大部分块走 CONT 路径）；实际归因需同构建参数的 P04 功能开关 A/B 与计数器证据。
- 重触发：19146 → 19020 均值（-0.66%），符合“只有每轮首块走完整 RESET→LOAD→COMMIT”的预期。
- E2E N=256：53969 → 53929 均值（-0.07%，含 CPU 分包/搬入/轮询，噪声内）。
- 8 KB LONG：485 → 485.8 均值（噪声内，说明新计数器/调度器关闭/CDC 改造没有引入数据面开销）。四种 burst 均值 544/873/984/1185 MBps，与基线一致。
- 10 组抖动：LONG 484–488（±0.4%），E2E 53907–53940（±0.06%），BURST8 584–586；无异常离群，复位后性能不劣化。

P01 硬件计数器自校验（`k`）：

- DMA：`rb=8192=wb=8192`（与“成功 R 响应 × AxSIZE / WSTRB 置位数”定义一致）；`bst=2`（8 KB 在 4 KB 边界被切成两次突发，符合设计）；`rw=2`（每次 AR 各等 1 拍）、`ww=0`。
- FIR：`bl=256`、`in=out=64`（每拍 4 样本）、`run=72 < c=73`（窗口仅相差 1 拍，不能拆解成“启动/收尾各 1 拍”）、`iw=ob=0`（无背压）。
- DMA 引擎窗口：8192 B / 528 周期 × 130 MHz ≈ **2016.97 MB/s**（约理论 97%）；这是引擎计数器窗口的结果，与 CPU 窗口的约 1.19 GB/s 分开登记，不能混用。
- CTR 单次 8 KB 拷贝 `cyc=484 MBps=1189`，与 `p` 的 LONG 486 属于同一窗口口径，互相印证。

P02/P04 板上证据：复位键连续 10 次后每次 `p` 均 `PASS`、`cpu_hz` 恒定、无锁死；`e` 中两次系数重载（RUN2 破坏/RUN3 恢复）err 分别 5077/0，证明 P04 的 dirty→reload→commit 路径在板上正确；`STREAM` 提速证明 HCLR 快路径生效。

未覆盖：`s` 调度器（P05）默认关闭未测；半写系数故障注入未做；功耗未测。结论：P01/P02/P04 可转✅，P00b（多次复位+重复性能）完成。

### L013｜进度复核与下一步建议（2026-11-16）

本次只读检查代码、原始日志和实现报告，没有修改 RTL/固件、运行新仿真或生成新镜像。P01/P02/P04 已有 §4.2 板测证据；P02 仍有一个未定位 unsafe、格雷码物理约束与 RAM 复位风险需审查，不能将整项勾选解释成 CDC 全部关闭。

P05 下一步优先修测试环境，再调逻辑：

1. `logs/wide_regression/system_P05/soc128.args` 实际传入 `fw=.../firmware_P05/fw128.mem`。而 `tb_soc_top_dual64.v` 用 32 位 `fwimg` 执行 readmemh 后自行打包；原始日志大量 Data truncated，首 SRAM 字为 `0000004f0000004f0000004f00010000`。这证明固件装载有误，足以破坏启动向量；现有早期 X lockup 不能作为调度器握手故障的证据。先改用同次构建的 `fw.mem`，加位宽/向量检查并重新验证启动，真实根因须以重跑结果确认。
2. 核对 P_SCHED_EN 从测试顶层到 fir_wrap 真正开启。目前 wrapper 默认 0，soc_top_dual64 实例未见参数覆盖；固件开启 SchedTest 不等于 RTL 调度器已开启。用独立测试配置开启，保留交付配置默认关闭直到验收。
3. `fir_sched.v` 的 done_r/err_r/err_code 在状态清除 always 与状态机 always 中重复赋值，需要统一寄存器驱动和置位/清除优先级；读回 CTRL/STATUS 拼接字段也需逐位核对。
4. S_LD_REQ 同拍更新 fir_in_page 与 dma_dst，而 dma_dst 取决于更新前的 fir_in_page，存在请求页与运行页错位风险；由 blk_idx 直接派生本次页或提前一拍锁存。输入 DMA 错误分支未见 err_r 置位，应补齐并做负例。忙时配置修改、地址对齐/范围/溢出、请求只接受一次等需验收。
5. 当前状态机是搬入→FIR→搬出严格串行，先做到正确；两页轮换本身不等于计算/搬运重叠，也不保证快于现有软件 ping-pong。之后另做事件驱动重叠版本并同口径 A/B。

建议用 wrapper+真实 dma6+SRAM 的最小测试，实际启动 2/4 块、跨页、CONT/独立块、背压和错误恢复，不能只例化调度器空闲即宣称通过；再跑 CPU 全系统、完整实现与上板。之后处理 P03 裕量及 CDC 剩余项；P06 outstanding 暂不优先。

修正 L012 的两项解释（原始数字保留）：STREAM 3858→3687 的同样本吞吐提高约 4.64%，耗时减少约 4.43%，但不能说每块 42.75 CPU 周期恰好吻合 41+1 个数据域周期。42 数据域周期在当前频率只约 22.70 CPU 周期，且 STREAM 大部分块用 CONT，P04 的独立块快路径不能直接解释全部提升，需相同构建参数下的功能开关 A/B 与计数器证据。FIR run=72、c=73 只说明窗口差 1 拍，不能解释为启动/收尾各 1 拍。DMA 8192B/528周期×130MHz≈2016.97 MB/s，约理论97%，是已测引擎计数窗口结果；CPU窗口约1.19GB/s，两者分开登记。

交接优先级：修正 P05 装载与使能 → 最小端到端调度正确性 → 全系统回归 → 实现/板测 → 调度重叠性能优化。当前固件8092B距离0x2000只余100B，新命令不得通过静默删掉已交付演示来冒充正常完整固件；专用裁剪测试镜像单独标识。

### L014｜FFA 四路核心可行性讨论（2026-11-16）

用户询问 Fast FIR Algorithm（FFA）能否用于当前系统。本次查阅 Tsao/Choi 2012 原始论文（DOI 10.1109/TVLSI.2010.2095892，作者论文亦见 https://ir.lib.cyut.edu.tw/bitstream/310901800/32432/2/IEEE_TVLSI_PFF.pdf 后部），并核对 quad 与 fir_dsp RTL；仅做评估，未实现或测得资源收益。

判断：可作为独立四路候选核心研究，保持每拍4个输入/输出样本，不等同于降为双路。目标是跨输出共享乘法，以预处理/后处理加减和寄存器换 DSP；不是 DMA 带宽优化，也不保证系统 STREAM 提升。当前核心已做82 taps对称折叠（4×41=164 FIR DSP），因此不可拿普通未折叠的4×82乘法器当比较基线，不能把普通 FFA 与对称折叠的节省比例直接相乘。

主要约束：82不是4倍数，四相长度不齐，文献特殊结构的整除条件需逐式验证；不能为凑长度单侧补零后仍假设对称关系不变。变换后输入/系数需要额外符号位，加减/除2若存在必须在足够精度下精确处理，最终一次舍入/饱和，与现核逐位一致。新内核需支持动态41系数reload/commit、CONT、history_clear、valid/ready停顿、同一块尾和采样顺序；DSP48E1实际位宽映射与级联流水必须重新评估。

建议：先写82 taps定点数学模型和乘法/加法/位宽清单，证明变换对任意对称系数等价，再写独立参数可选FFA核心，不覆盖已上板核心；测满量程/随机/冲激/系数切换/独立与连续块/背压，然后核心综合、完整130MHz实现、同口径核级和系统测试后才决定合入。资源按LUT/FF/BRAM/DSP整体判断，保持四路持续吞吐并核对启动延迟；功耗需另测。主线仍先修P05测试装载/使能并完成调度正确性，FFA为未承诺收益的可选研究项。

### L015｜提交冻结日期与音频采购登记（2026-11-16）

用户明确：26号提交所有作品，留两天整理报告/PPT/视频，24号必须完成优化与最终硬件软件。本文件新增硬截止与建议里程碑。用户已选 ADC：https://e.tb.cn/h.jkP6rHH7Vt9nz4F?tk=qf7Y6Vit34G；DAC：https://e.tb.cn/h.jPyfJlmAJ0K7H3D?tk=lSgC6ViG13w 。本次网页工具无法打开两条淘宝短链接，模块芯片、版本、供电、晶振、模拟接口、DAC是否带功放均未核实；不能登记为已确认兼容，已向用户询问商品标题/芯片型号及板载晶振情况。

用户随后补充：ADC商品标题为“I2S ADC 音频I2S采集卡模块”（芯片仍未确认），DAC为“GY-PCM5102 I2S IIS”（可按PCM5102系列方向继续核对，板版本/供电/引脚未确认）。HU108/HU287不作为芯片型号。

音箱建议：若 DAC 为线路输出，使用带模拟 AUX/RCA 的成品有源音箱。桌面便携候选 Edifier R19U（官方规格有 AUX/USB），需要更大音量可选 R980T（官方双RCA、12W×2）；实际购买版本接口与到货时间需确认。接线走 DAC 模拟输出→音箱模拟输入，不能使用USB数字音频绕过FPGA DAC。若模块实为带功放/桥接输出，连接方案需另核对，不能直接插有源音箱线路输入。

建立采购清单和时钟/电平待确认项，未执行下单，未修改RTL/固件。本次推荐引用制造商规格，不对价格或商家库存作未核实承诺。

### L016｜ADC候选收敛：WM8782S或PCM1808（2026-11-16）

用户说明 ADC 尚未选定，候选 WM8782S / PCM1808，商家资料较少。核对原厂资料：WM8782支持16–24位、I2S、主/从、硬件引脚配置；PCM1808支持24位I2S、主/从、硬件引脚配置，芯片为5V模拟/3.3V数字供电。两者均需要合法MCLK，支持主模式不代表内部自带主时钟振荡器。48kHz下两者都能满足本演示，模块板的晶振、跳线、电源和引脚资料完整性优先于芯片最高采样率。

建议倾向带明确原理图、模式说明与板载音频时钟的PCM1808成品板；若只有WM8782板资料完整，则选WM8782，非强制指定芯片。向商家确认芯片/板版号、供电与IO电平、晶振频率、48kHz主模式设置、I2S数据格式/slot、输入接口与满量程。未确认前不登记采购完成。

候选时钟方案：ADC板的音频时钟作共同采样时基，ADC主模式输出BCLK/LRCLK给FPGA接收与PCM5102 DAC，FPGA将处理后数据送DAC；与130MHz数据域经异步FIFO交互，具体布线/时序需确认。不要让FPGA和ADC同时驱动时钟，也不要各自自由运行采样时钟却忽略长期漂移。截止24日冻结要求不变。

原厂依据：https://www.ti.com/product/PCM1808 ；https://statics.cirrus.com/pubs/proDatasheet/WM8782_v4.8.pdf 。未改RTL/固件，无新板测。

### L014｜P05 根因定位与修正（2026-11-16）

按 L013 执行。三个“假故障”和一个真 bug 被分开：

1. **镜像宽度错误（假故障）**：系统 TB 用 32 位 `fwimg` 读 128 位 `fw128.mem`，`mem[0]=0000_004f_0000_004f_0000_004f_0001_0000`，SP/向量被破坏 → 早期 `LOCKUP (val=x)` 与调度器无关。改用同次构建的 `fw.mem` 后正常启动（`FIR DEMO PASS`、`STREAM cyc=3829 err=0 PASS`）。TB 现已在装载后强制检查 `mem[0][31:0]==0x1_0000` 且复位向量 bit0=1，否则直接报 `BAD FW IMAGE` 并提示用 32 位镜像。
2. **计时器方向（假故障）**：`SYST_CVR` 是向下计数，`CVR - t0` 得 `4294967183`；已改为 `syst_stop(t0)`。
3. **TB 消息策略（假故障）**：TB 只认可 7 条启动消息，`SCHED*` 被判 `extra message`；已按 `P_SCHED_EN` 放行并把 `SCHED PASS` 打印为 `[OK]`。
4. **真实 bug：调度器读地址错接 `sw_addr`**。`fir_sched` 只有一个 `bus_addr`，读回比对所有 `0x30x` 窗口均返回 0 或旧写地址对应的寄存器（曾表现为“STRIDE 读回 504”）。修正：新增 `bus_raddr` 端口，`fir_wrap` 接 `read_addr`，读译码用 `bus_raddr[5:2]`，写译码仍用 `sw_addr[5:2]`。

同时按 L013 完成：`done_r/err_r/err_code` 单一驱动（W1C 与 FSM 不再抢驱）；CTRL/STATUS 读回位域总宽修正为 32；页/地址改由 `blk_idx[0]` 组合派生；配置校验扩展（BLEN 8..508/16 B 对齐、NBLK 1..256、SRC/DST/STRIDE 16 B 对齐、STRIDE≥块字节、起止不越 64 KB）；忙时配置写冻结、`start` 只在完全空闲时锁存；输入 DMA 错误分支补 `err_r`。

参数链路已验证：新增零等待探针 `tb_sched_probe`，细化后打印

```text
PROBE wrapper.tb.P_SCHED_EN = 1
PROBE soc_top_dual64.P_SCHED_EN = 1
PROBE fir_wrap.P_SCHED_EN = 1
```

wrapper 级验收（`-Suite fir -CaseFilter fir128 -RunTag P05r`，`tb_fir128_sched`）：

```text
P05 lane3 BLEN readback=123 (expect 123)
P05 scheduler register window: readback all match     /* 308/30C/310/314/318 唯一模式全对 */
P05 bad-config STATUS=00010004 (expect err + code 0x01)
==== FIR128+DMA TB ALL PASS ====
```

基用例 `fir128_dma`（`P_SCHED_EN=0`）仍 ALL PASS，交付路径不变。

待完成：`soc128_sched`（RunTag P05s）端到端 2 块 CONT 真搬运+真 FIR；通过后写实现/板测；两页轮换目前仍是搬入→计算→搬出串行，重叠版本另做 A/B。

收尾（同日后续，RunTag P05av / P05final）：新建**秒级**单元测试 `tb_sched_unit`（fir_wrap P_SCHED_EN=1 + B 端口突发式行为 DMA 响应器，不依赖 dma6/CPU 启动），在 18 µs 仿真内先发现“输出全零”的真因是**测试激励幅度**：数据/系数都是 Q15（输出右移 15），冲激幅度 1 乘 Q15 系数后合法地为 0；改为 tap0=0x4000、冲激=0x4000、期望 0x2000 后：

```text
[RSP] load  00002000 -> 40002400 len=1008 / done
[RSP] store 40002800 -> 00004000 len=1008 / done
[RSP] load  000023f0 -> 40000400 len=1008 / done
[RSP] store 40000800 -> 000043f0 len=1008 / done
  done_blks=2 (expect 2)
  [CORE] act_valid=1 bank=1 c1_0=4000
==== SCHED UNIT ALL PASS ====
```

注：第二块地址 `0x23f0/0x43f0` 是 stride 偏移，不是错位；两块页翻转（0x2400/0x2800 ↔ 0x0400/0x0800）均正确。

系统级同一激励下 `soc128_sched`（32 位 fw.mem、P_SCHED_EN=1）最终 **==== SOC TOP ALL PASS ====**；全量回归 memory 9 + fir 10 用例全部通过（新增 `sched_unit`、`fir128_sched` 两个用例）。测试镜像 `logs/firmware_P05`（SchedTest，`sched_test_only=true`，裁剪 e/w/k 演示，不冒充交付固件）；默认 `P_SCHED_EN=0` 交付路径未变。

仍待：实现（板级构建需给 board top 开 P_SCHED_EN=1 的专用变体）+ 上板验收；两页轮换目前仍是搬入→计算→搬出串行，重叠版本另做 A/B。

### L017｜ADC/DAC模块资料实读与接入方案（2026-11-17）

用户提供PCM5102商家资料网页，并把PCM1808说明书/例程和PCM5102手册放入doc/手册。本次直接下载商家页面成功，读取PCM1808模块说明书（RTF封装.doc）、ESP32例程及两颗芯片PDF，并核对板图/手册第16页ADC模式表与第25页DAC三线PLL说明。详细接线、配置和来源见《音频演示采购与截止安排》的2026-11-17核对节。

模块确认范围为所给资料版本。PCM1808图示板要求5V与3.3V同时供电，板图未见晶振，配套ESP32例程提供SCKI/BCK/LRCK。此前“ADC板自带音频时钟”的候选前提需补充外部MCLK。建议12.288MHz 3.3V有源振荡器→ADC SCKI，MD1=MD0=1、FMT=0，ADC主模式48kHz输出3.072MHz BCK与48kHz LRCK，FPGA与DAC共用这组时基。

PCM5102商家说明为PCM5102A模块VIN=5V、3.5mm立体声线路输出，支持三线I2S。建议DAC SCK保持低、FLT/DEMP/FMT=0、XSMT=1，各三焊盘仅桥接所选一侧。商家明确原理图仅供参考并与实物有出入，实际供电/焊桥仍待核实。线路输出接有源音箱，按芯片≥1kΩ负载要求使用。

这是接入设计建议，未生成RTL、固件或新bit，尚无音频联调结果。FPGA最终管脚、实物焊桥、供电取电点及外部时钟物料需后续确认，24日冻结约束继续执行。工具提取材料位于logs/audio_docs_review，源文件哈希见source_manifest.json。

### L018｜P03 时序攻坚与 P05 板级变体失败归档（2026-11-17）

目标与起点基线：P05 板级变体（P_SCHED_EN=1）首次构建在 130 MHz 域 WNS −2.800 ns / TNS −2200.720，脚本拒绝出位流，失败端点全在 `fir_wrap_inst0/g_sched.u_sched` 内；交付基线 `P04` 构建为 WNS +0.044 / WHS +0.044，`native504_patch` 为 +0.000，即本设计的 130 MHz 从来是「刚过线」。本轮目标：先让变体收敛，同时给交付路径留下可复现的时序证据。

改动文件与实际行为：
- `src/axi/fir_sched.v`：删除 `blk_idx * r_stride` 与 `r_nblk * r_stride` 两处 32×32 组合乘法；块地址改为 `cur_src/cur_dst` 累加（每块完成 `+r_stride`），SRAM 范围改为**每块**判定 `cur + blk_bytes > 64 KB`（新增错误码 `0x02`），配置检查不再依赖乘法。顺带修掉一处被注释吞掉的真实缺陷：`S_LD_WAIT` 里 `err_r<=1` 与 `dma_req<=0` 原本被并进注释行，输入搬运出错时错误态会挂死。
- `src/axi/dma6.v`：存储侧队列改为带寄存输出的 FWFT（`w_head`/`w_hvld`/`wp_nx`），`m_wdata/m_wstrb/m_wvalid` 全部由寄存器驱动；`grant_pulse` 清空 head。吞吐保持 1 beat/cycle（带宽回归逐位不变），仅在空→非空多 1 拍延迟。
- `tools/build_board_wide.tcl`：第 7 参 `perf` 选择 `synth_design -directive PerformanceOptimized`，第 8 参 `fan` 在布局后追加 `phys_opt_design -directive AggressiveFanoutOpt`；默认行为不变。

设计决定 / 寄存器和语义变化：调度器错误码新增 `0x02`（块越界）；DMA 写通道有效性与数据改为寄存器输出，等价于标准 AXI 主机行为，不改变任何寄存器映射。

运行命令、RunTag、编译参数：
- 变体构建：`vivado.bat -mode batch -source tools/build_board_wide.tcl -tclargs 128 bit P05sched logs/firmware_P05/fw128.mem 2 1 [def|perf]`
- 交付基线构建：同脚本 `-tclargs 128 bit P03base src/firmware/fw.mem 4 0 def`（独立工作目录 `logs/_run_P03base`，`-nojournal -nolog`，避免与并行构建抢 `.Xil`）。
- 回归：`tools/regress_wide.ps1 -Suite fir|memory|system -RunTag P03fwft`。

验证范围、原始日志、失败/中断及未验证项：
- 时序演进（130 MHz 域）：带乘法 −2.800 → 去乘法 −0.039 → 换 `PerformanceOptimized` 综合**结果完全相同**（−0.039）→ 加 FWFT 后变体 −0.052。
- 变体 `P05sched` 最终：WNS −0.052 / TNS −0.555 / 28 失败端点 / WHS +0.036，**无位流**。
- 交付基线 `P03base` 最终：WNS **+0.002** / TNS 0 / 失败端点 0 / WHS **+0.021** / THS 0 / WPWS 2.716 无失败，位流已生成。
- 回归 22 例全 PASS：memory 9（sram/sram64/merge64/dma32/dma64/bandwidth64/wide64/wide128/wide128_stall）、fir 10（含 `sched_unit`、`fir128_sched`）、system 3（`soc64`/`soc128`/`soc128_sched`，STREAM cyc=3926 perblk=981）。带宽数值与改动前逐位一致（DW64 2081 cyc、DW128 1041 cyc，eff 98%）。
- 未验证：`P03base` 位流**未上板**，不能替换当前基线。
- 操作教训：system 套件不可传调度器自检固件，`soc64/soc128` 的 RTL 是 `P_SCHED_EN=0`，会因缺 `SCHED` 行报 FAIL（本轮已踩并纠正）。

板上原始串口 / 测量窗口 / CPU与数据域实际频率：本轮无上板记录；沿用 L012/§4.2。时钟 `clkout0`=70.270 MHz、`clkout1`=130.000 MHz 未变。

资源、setup/hold、DRC/CDC 与功耗证据：失败主因是布线而非逻辑：最差路径 7.573 ns 中**路由占 6.144 ns**（逻辑 1.429 ns / 10 级），跨约 30 个 slice；`coeff_stage` 地址网扇出 274，单根 1.346 ns；`rd_is_b_reg_1` 扇出 48，0.819 ns；West 方向拥塞 98.5%（FIR 167 个 DSP 集中）。已排除工具手段：综合策略无效、`phys_opt` 第二遍因布局后 WNS≥0 被工具 `32-383` 直接跳过。CDC 维持两域结论：`clkout0`/`clkout1` 唯一跨界点是 `axi_async_bridge` 五通道异步 FIFO（格雷指针 + 两级 `ASYNC_REG`），FIFO 数据 RAM 直通路径工具无法自证，按指针协议与写入稳定期论证；`set_clock_groups -asynchronous` 使领域内 crossing 呈 `User Ignored`，不据此宣称「CDC clean」。

固件/bit/DCP 路径及 SHA-256：
- `logs/board128_build_P03base/soc_board128.bit`（未上板），SHA-256 `8F6A65F7FD282BB5B239BAC4D7530AD8FDD32A6ED2AEAFA41D71983B1F56D600`。
- `logs/board128_build_P05sched/` 只有 `routed.dcp`/`impl.dcp` 与报告，**无位流**。
- 既有基线构建 `logs/board128_build_P04`、`board128_build_native504_patch` 未被覆盖。

对比结果、能否替换当前基线、回退路径：`P03base`（+0.002）比在用的 `P04`（+0.044）余量更小，**不建议替换**，继续用当前上板位流。FWFT 改动功能已验证、时序中性（变体 −0.039→−0.052 属不同布线的量级内差异），保留；若后续要恢复旧结构，回退点为 `dma6.v` 的 `queued_wdata = e_buf[wp]` 组合读出版本。

下一步；计划表哪些项可以勾选：本轮**不勾选 P03**（布线后无失败已达成，但内部目标 WNS≥0.1 未达，且余量较上一版下降），P05 保持 🔄 并补记板级变体失败。后续若要真正拿裕量，方向是降低 `fir_wrap` 读/写通路的高扇出与跨模块跨度（读解码地址流水、`coeff_stage`/`in_even`/`in_odd` 阵列拆分或多级 mux），或换更宽松的时序收敛策略；这些属于新变更，需单独构建验证。

### 后续日志模板（复制后追加，勿改历史）

```text
Lxxx｜任务 ID / 日期 / 执行者
目标与起点基线：
改动文件与实际行为：
设计决定 / 寄存器和语义变化：
运行命令、RunTag、编译参数：
验证范围、原始日志、失败/中断及未验证项：
板上原始串口 / 测量窗口 / CPU与数据域实际频率：
资源、setup/hold、DRC/CDC 与功耗证据：
固件/bit/DCP 路径及 SHA-256：
对比结果、能否替换当前基线、回退路径：
下一步；计划表哪些项可以勾选：
```
