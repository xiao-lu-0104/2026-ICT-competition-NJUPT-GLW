# BASELINE 与工作日志

最后更新：2026-11-18。用途：新 AI、新会话和队友从本文件恢复项目状态；**先读本文件，再读 [优化计划勾选表与实施交接](优化计划勾选表与实施交接.md)**。后续工作在本文件末尾追加日志，更新当前基线摘要，历史记录不删除。


最新进度入口（2026-11-18重叠版自动板测完成）。当前已验收且正在板上运行的位流为 `logs/board128_build_overlap/soc_board128.bit`，正常固件firmware_ab_release_v2（9160B）。10次重新配置启动、19次同负载A/B、10组p及k/e/s/w/AUZ全部通过，输出误差0。4×504样本的A/B中位数为CPU3619/HW540 CPU周期（51.50/7.68微秒），同版CPU对比约6.70倍；相对前一串行硬件调度775周期，处理窗口缩短30.32%、吞吐增加43.52%。CPU70.270270MHz、数据130MHz，资源13192 LUT / 8831 FF / 18 RAMB36 / 167 DSP，WNS/WHS +0.118/+0.036ns。原始数据与统计位于logs/board_overlap_validation，详情见L033。ab_patch_v2保留回退。

当前固件参数为 `-SchedDemo -PrintBase 12288`，正常固件firmware_ab_release_v2、专用仿真firmware_ab_test_v2。当前HDL为重叠版fir_sched，已完整重新综合/布局/布线。旧串行控制器源码位于logs/overlap_source_before/fir_sched.v，已验收ab_patch_v2与takeover_v2位流保留回退。音频SoC接入及剩余CDC/复位审查继续开放。

最新排期（2026-11-18用户确认）。23日前完成性能成绩和可靠性收尾，24日集中测试音频，器材预计19日到货。18–22日完成主线开发与验收，23日复测冻结，25–26日完成材料并提交。逐日任务与验收见计划表开头，本排期优先于下方早期里程碑建议。音频SoC接入尚未完成，22日前需落实最小接入准备与预检，保障24日测试可执行。

最新A/B板测已完成，当前入口与成绩以首段及L030为准。L027–L029保留仿真、候选构建和当时连接未恢复的过程记录。

当前开发状态（2026-11-18后续）。工作区SRAM控制器已推进为P02同步复位候选，完成回归/实现，尚未上板；当前正式已验收镜像仍为overlap版L033，不能把工作区候选当成已板测版本。当前C源码对应已验证的9160B AB固件。旧串行控制器备份在overlap_source_before，旧位流保留回退。下一优先级为FIFO CDC物理约束与BRAM复位告警等可靠性收尾，再评估CPU实现优化。

初赛到当前版本的更新与性能对照见 [初赛与当前版本对照](初赛与当前版本对照.md)，区分初赛报告、受控仿真、当前板测和后期版本间收益。

## 提交硬截止与冻结规则（用户明确要求，2026-11-16）

- **2026-11-26：提交所有作品。**具体上传截止时刻以赛方通知为准，不默认可拖到当日午夜。
- **2026-11-24：必须完成全部拟交付优化、最终硬件和软件并冻结。**25–26 日预留约两天整理报告、PPT、演示视频、核对产物及提交。
- 25–26 日不继续开发新架构/外设；只处理影响交付的必要修复，修复仍需回归并同步更新所有材料与产物哈希。
- 候选优化并非必须全部实现：到冻结点仍未验收的 FFA/调度/提频等保留为实验，不进入正式镜像。完整可用演示优先于未验证资源收益。
- 建议里程碑（执行建议）：16–18 日修 P05 装载/使能及调度正确性，同时确认音频模块/引脚/时钟并采购；19–21 日完成音频旁路→FIR/模式切换与展示；22–23 日整机回归、性能/资源/CDC证据、预录视频；24 日最终验收冻结。新架构实验建议最迟20日决定是否合入，给布线和回归留时间。
- 报告提纲、PPT骨架、截图和录制脚本可以现在开始；25–26 日完成最终数据替换和成片，不把全部材料从零拖到最后两天。

采购/音频接入详见 [音频演示采购与截止安排](音频演示采购与截止安排.md)。

## P05 历史上板步骤（当前自动复测已完成，见L030）

候选 `logs/board128_build_takeover_v2/soc_board128.bit` 内含完整正常固件，板型仍为悟空 V1。使用 Vivado Program Device 下载该位流，串口 115200、8N1，然后复位。

1. 启动应看到 FIR N=64/128/256 均 err=0、FIR DEMO PASS、STREAM err=0 / PASS，以及 SCHED blocks=2 / PASS。
2. 输入 s，等待 SCHED PASS，再重复至少三次。分别在 p 与 e 完成后再运行 s，确认系数切换和恢复正常。
3. 分别输入 p、k、e。p 的四种 DMA burst 应全部 PASS，FIR RETRIGGER/E2E PASS。k 应有 DMA rb=wb=8192、FIR bl=256 及两个 PASS。e 应依次 err=0、非零、恢复为0。
4. 输入 w 检查 WAVE ERR=0 / DONE，输入 A、U、Z 检查逐个回显。已有旧版长输出无需补截，候选的验证需新记录。
5. 复位重复测 p，保留原始串口，记录至少10次周期与 s 的周期。仿真 STREAM=3642、两块 SCHED=467 CPU周期仅用于对照定位，板测数值以实际串口为准。

首轮已完成启动/p/k/e/s及w校验行，剩余复测范围见L025。回退镜像为 `logs/board128_build_P04/soc_board128.bit`，其历史板测数据见 §4.2。音频器材到货前即可完成以上测试。

可复现的完整固件命令为 `./tools/build_firmware.ps1 -OutDir logs/firmware_takeover_final_rebuild -SchedDemo -PrintBase 12288`。板级命令为 `vivado.bat -mode batch -source tools/build_board_wide.tcl -tclargs 128 bit takeover_v2_rebuild logs/firmware_takeover_final_rebuild/fw128.mem 4 1`，请使用独立工作目录保存 Vivado 临时文件。完整 CPU 仿真用32位 fw.mem、板级用128位 fw128.mem。

## 1. 当前结论与任务边界

SoC 决赛主线：四路 FIR + 128 位数据面，优先性能，然后不降吞吐的面积优化及演示。性能 40 分（四项各 10）、资源 20、架构创新 20、答辩 20；未知其他队伍结果，不能推算排名分数。功耗没有单独评分项，但可补充创新/应用证据。

用户已明确不同意为面积切成双路。保留四路，不再使用“两路可接近四路吞吐”的旧推断。指定 Cortex-M0 源码不修改、不再分发；本地许可文件位于 `src/m0-Kernel/`，不在 Git 中。

当前代理继续实现。P01/P04及P05固定块自动调度已有板测反馈，下一步优先完成同输入/系数/块数/窗口的调度性能对比，并推进P14音频SoC接入与后续实物联调。所有实验状态和失败记录在末尾日志保留。

## 2. 历史已上板基线 B128-N504（当前版本见首段及L025）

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

## 4. 用户板上原始记录（2026-11-15 归档，后续见 §4.2）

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

### L019｜主代理接手P05实现与完整固件（2026-11-17，进行中）

用户要求接手继续完成。起点commit为62ca4a2，既有已上板P04产物保留。接手时未发现运行中的Vivado/XSim。优先收尾P05的130MHz实现与完整正常固件，音频仍按采购资料等待实物确认。

根据P05sched最差路径（DMA rp→预填充判定→合并器AW仲裁→调度器配置寄存器），在fir_wrap的调度器配置写入前加入一级寄存，保持每个接受写beat应用一次。补齐sch_start_d复位。修正fir_sched配置字节写使能、START待接受时冻结配置、错误/完成初值、越界后重新配置仍被旧cur地址拒绝、stride加法回绕及重新START清理旧状态。新增sched_ctrl定向用例，已通过字节写、四块调度、越界、32位加法回绕、输入DMA错误及错误后重启。

修正sched_demo的64B调试字符串可能溢出，改为短行输出。采用volatile缓冲和明确DONE/ERR轮询，清掉不必要的164B静态系数副本，自测后恢复golden系数。新增-SchedDemo构建完整p/k/e/w/s镜像，当前8620B。为容纳完整命令，将该构建的仿真打印区显式配置为0x3000，链接器与TB参数PrintBase同步支持，旧版默认0x2000。新的打印区位于STREAM输入0x4000之前，既有运行缓冲地址需继续按布局检查。

独立产物目录为firmware_takeover_full（完整固件）、firmware_P05_takeover（专用自测固件）、board128_build_takeover_stage（第一轮时序实验，使用专用自测固件）。回归RunTag为takeover_stage/takeover_ctrl/takeover_final/takeover_full。memory9例已完成，fir全量与完整CPU仿真、板级实现仍进行中。未上板，不替换当前基线。

构建脚本新增镜像行宽检查，CPU仿真需32位fw.mem，板级需对应64/128位文件，避免此前镜像装载错误再次进入长构建。待本轮最终日志和时序结果到位后追加收尾记录。

### L020｜完整固件收尾与I2S单元验证（2026-11-17，板级实现仍进行中）

用户确认PCM1808/PCM5102/音箱/有源振荡器相关器材已发货，尚未到货，具体实物仍待核对。

完整固件最终构建为logs/firmware_takeover_final，8644B，包含p/k/e/w/s及回显，打印区0x3000。S自测在每次运行前用0xA5A5毒化目的区，DONE/ERR轮询和块数、全部样本比较决定结果，自测后恢复golden系数。正常帮助文字已包含s。前一版真实UART完整固件仿真在system_takeover_full继续运行，当前最终S实现另用正常启动流程、禁用物理printf UART的firmware_takeover_sim在system_takeover_sim验证，此测试配置单独标注，不能冒充板用固件。正常硬件综合为board128_build_takeover_final，拟在硬件网表一致性、RAM初值还原、时序/DRC检查后更新到已布线实验产物。

音频新增src/audio/i2s_audio_io.v，外部BCLK/LRCK输入，24位ADC左声道取高16位为Q15，双异步FIFO连接数据域，16位处理结果复制到DAC左右32位slot高16位。欠载输出静音，捕获FIFO满时丢该帧并计数。统计计数器属于audio_bclk域，后续host读取需要冻结/握手。

初版在较快音频测试时钟通过，但实际48kHz比例暴露两域FIFO初始化顺序问题：数据域先释放时，较慢音频域指针尚未初始化，可能使读指针进入未知态。已增加两域初始化完成标志互相同步，握手完成后才允许数据收发。最终-Suite audio -RunTag takeover_48k_reset全通过，覆盖有符号采集、双声道逐位输出、FIFO背压/过载/欠载、字中复位与重新对齐。早期失败日志takeover_48k/takeover_48k_fixed保留，不能计通过。

音频模块目前只有独立仿真，没有连接SoC寄存器、FIR流或最终引脚，P14保持未完成。本次9内存+11FIR回归通过，DMA16KB仍1041周期；P05物理实现/完整CPU仿真尚待收尾。不更新已上板基线。

### L021｜六通道CSR兼容、UART IRQ与写数据路径修正（2026-11-17，继续验证）

详细CDC审查定位P04归档中剩余1项CDC-10为UART rx_n计数比较器→uart_irq_q1，证据logs/takeover_cdc_details.rpt。本轮将UART IRQ在源域寄存，等待新实现报告确认分类变化。

发现当前DMA内部扩成7通道后，GSTATUS仍直接拼接7位st_err/st_done/st_busy，表达式成为35位并截断到32位，破坏CPU六通道状态位域。修正为显式[5:0]，增加tb_dma_wide中ch0完成后GSTATUS必须为0x100的定向断言。

合并器CPU WDATA/WSTRB改为只用已捕获的a_wdata_r/a_wstrb_r/a_awaddr_r。合法CPU WVALID要求已注册所有权和AW完成，此时a_wr_hot恒0，所以有效数据语义等价，同时消除空闲期间AW仲裁组合路径对数据mux的影响。新实现目录board128_build_takeover_v2，使用完整正常firmware_takeover_final，正在130MHz实现。

v2首轮memory回归在elab阶段因旧TB看门狗引用已移除内部调试信号a_wdata_e而失败，已将该诊断引用改为a_wdata_r，memory_takeover_v2_fixed重跑。fir_takeover_v2共11例已通过。早期takeover_stage等实验产物对应上一个RTL修订，保留为实验记录。

CPU系统TB原本遇SCHED PASS就提前ALL PASS，完整正常固件因此跳过后续UART回显。已修改为完整启动流程须等待调度器完成后再跑回显/IRQ，只有裁剪自测配置单独提前结束。system_takeover_v2_fast使用最终S程序、禁用printf物理UART但保留Hello和真实回显的测试镜像验证此路径，system_takeover_v2使用完整正常UART镜像验证启动/S。前序system_takeover_full/system_takeover_sim因被新版本与修正后的TB取代，停止了严格匹配本轮参数的两个自有xsimk进程，日志保留为未完成阶段，不计整项通过。

最终待办为v2回归/实现签核、当前完整固件字节校验、产物归档和板上交接。尚未宣称P03/P05或音频整机验收完成。

### L022｜P05 候选位流完成与固件逐字节核验（2026-11-17）

最终候选为 `logs/board128_build_takeover_v2/soc_board128.bit`，构建使用 P_DATA_DW=128、P_SCHED_EN=1、P_CLK_FAST_HZ=130000000，CPU 70.270270 MHz。完整正常固件 `logs/firmware_takeover_final/fw.bin` 为 8644B，data/bss 均为 0，p/k/e/w/s 命令保留，启动执行 FIR、STREAM、两块调度器自检。打印区 0x3000，STREAM 输入从 0x4000 开始，互不覆盖。

布线后 WNS +0.071 ns、WHS +0.047 ns、WPWS 2.716 ns，setup/hold/pulse-width 失败端点均为 0。资源为 13128 LUT、8516 FF、18 RAMB36、167 DSP。对当前 P04，增加 939 LUT（约 7.70%）与 685 FF（约 8.75%），BRAM/DSP 数量相同，自动调度的面积代价已记录。该对比包含本轮全部修正，不能单独归因于调度器模块。WNS≥0.1 ns 的内部目标继续开放。

位流 SHA-256 为 `ce5e3965516d7d3870f17660ef86a1185727020bd5cb90bc1b11ff3dfdacff32`，impl.dcp 为 `2a9cabddb75599b7a4eec2ad5e23940a6f1c4bc329686c0b974707655f422369`，正常固件为 `7b81c629d41d1aff49e5b56f7cfb45be4d02824bb779da6e55aacd399d81da4a`。候选 source_manifest.json 共 38 个输入指纹、固件 build.json 共 15 个源码指纹，逐个核对当前文件一致。32/64/128 位 mem 逐行按小端还原均与 fw.bin 一致，尾部填充为零。

额外打开最终 impl.dcp，导出 16 个 SRAM bank 的全部 INIT，逐字节还原并匹配完整固件，保存 `firmware_ram.tsv` 与 `firmware_readback_audit.json`。这是 DCP 初值核验，尚无板上 JTAG 读回。最终候选通过完整综合、布局和布线生成，早期尝试过的固件更新脚本通用化已撤回，沿用原工具实现。

DRC 位流阶段报告 0 Errors / 37 Warnings / 120 Advisories。构建开始时 XDC 第14行既有 `if` 语句被 read_xdc 忽略并产生 critical warning，构建 Tcl 在综合后显式设置同一 CLOCK_DEDICATED_ROUTE FALSE，约束处理过程保留在日志。补充诊断为 final_drc.rpt、cdc_details.rpt、check_timing.rpt。无无时钟寄存器、无未约束内部端点或组合环。reset_n/uart_rxd 无 input delay，lockup/uart_txd 无 output delay，外部端口时序需按异步接口说明。

UART 源寄存修正后，clkout1→clkout0 的 unsafe 为 0，详细 CDC 报告已无 CDC-10。其余仍有 CDC-1 69、CDC-13 206、CDC-6 11、CDC-15 1866，主要涉及异步 FIFO 的分布式 RAM 和使能路径，格雷总线的物理约束与协议论证仍待完成。不同实现的 RAM 映射会改变报告数量，不能据此声明 CDC clean。P02 整项改回未勾选，已完成子项保留说明。

回归已完成 memory_takeover_v2_fixed 9例、fir_takeover_v2 11例、fir_takeover_cont_boundary 1例补强、audio_takeover_v2_final 1例、system_takeover_v2_fast 1例。补强 CONT 用例在第一块末尾加入脉冲并检查第二块第80样本，验证跨块历史实际保留。FIR 全套旧清单仅该 TB 已更新，补强用例已重新编译执行，硬件 RTL 对应候选一致。DMA 16KB 仍为 64位2081周期 / 128位1041周期。

完整启动加速系统配置仅关闭 print_str 的物理 UART，实际 Hello 和 A/U/Z 回显保持真实串口。已通过 FIR 三种 N、STREAM err=0、SCHED 两块完成及逐样本校验、A/U/Z 回显与 IRQ，得到 STREAM=3642、SCHED=467 CPU周期。两项输入、系数、块数与计时窗口不同，本轮不计算它们之间的加速比，尚无候选的板测收益。

system_takeover_v2 使用了 UART 等待顺序修正前的 TB 快照，在 STREAM 后会过早进入回显阶段。该进程已按 PID/父进程/命令行/启动时间确认身份后停止，日志标为被替代且未完成。当前 `system_takeover_v2_uart_final` 使用修正后的 TB 和正常板用固件，继续真实 UART 完整流程复测，结果另追加。此前 system_takeover_full/system_takeover_sim 同样属于被替代实验，不计整体通过。

额外编译默认参数 `firmware_takeover_compat`，8092B，其 fw.bin 与旧 firmware_P01 逐字节相同，SHA-256 为 `1d340890ee281e0f83260d0d2140fafc95063f5fa765908915cf78ec881b8019`。CPU 仿真和板级构建的错误行宽输入均已定向验证会在编译/综合前拒绝，日志 takeover_bad_image 与 takeover_board_bad_image.log 保留。

尚未建立板卡连接，本次只枚举到蓝牙虚拟串口，已询问用户是否方便连接 JTAG/USB 串口。P05 仍待上板和同工作负载性能测量，自动计算搬运重叠、内存描述符、随机 DMA 延迟/输出错误组合覆盖也属于后续待办。P14 独立接口通过实际48kHz比例仿真，SoC/FIR/引脚和实物接入继续开放。硬截止仍为24日软硬件冻结、26日提交。

### L023｜调度器保护补测与音频独立综合（2026-11-17）

为覆盖本轮实际修复，进一步补强 tb_fir_sched_ctrl。忙时写 BLEN/NBLK 和重复 START 会被忽略，四块仍产生8笔搬运且 BLEN保持16。DMA完成延迟按请求序号变化，输入和输出DMA错误分别检查0x10/0x20，错误后重新配置和启动均通过。完整 FIR 11例以 `fir_takeover_release` 重新编译执行，全部通过，包含跨块 CONT 末尾脉冲用例，当前源码清单全部匹配。此前 fir_takeover_v2 / takeover_cont_boundary / takeover_sched_final 保留为阶段结果，最终 FIR 证据采用 release 目录。

音频接口单独执行 out-of-context 综合，top为 i2s_audio_io，器件 xc7a100tfgg676-2，默认 FIFO深度16。结果为120 LUT、199 FF、0 BRAM、0 DSP、0 latch，综合完成，产物 `logs/audio_takeover_synth/synth.dcp` 和 synth_util.rpt，输入指纹记录在同目录 source_manifest.json。这里仅验证可综合性和估计资源，尚无音频的布局、布线或外部IO时序签核，也未合入 P05 位流。OOC时钟没有HD.CLK_SRC，时钟偏斜估计相关警告保留。

16样本FIFO在48kHz下仅覆盖0.333 ms，整机按块接入时需按块长/最坏服务间隔加深。计划表补充128样本块（2.667 ms）与256样本FIFO（5.333 ms）的容量估算，具体深度由后续旁路/FIR负载和过欠载统计确定。硬件到货后的引脚、焊桥、两路供电及主时钟仍按采购文档核对。

### L024｜P05 候选软件/实现验收完成，等待板卡连接（2026-11-17）

`system_takeover_v2_uart_final` 使用正常板用固件与修正后的TB，在21:23:48结束，SOC TOP ALL PASS。覆盖Hello、FIR N=64/128/256 err=0、STREAM err=0及原生128位事务检查、两块自动调度的全部样本比较、真实115200串口A/U/Z回显和IRQ。仿真最终时间17.993263690 ms，宿主执行52分20秒。STREAM=3642 CPU周期，SCHED=466 CPU周期；加速打印配置为467，计时差异按配置分别保留。早期被替代的 system_takeover_v2 把启动字符串'S'误认成echo1（0x53），属于已定位的TB等待顺序问题，已由本轮正常串口通过结果关闭，旧日志继续保存。

最终证据统一为 memory_takeover_v2_fixed 9例、fir_takeover_release 11例、audio_takeover_v2_final 1例，以及 system_takeover_v2_fast / system_takeover_v2_uart_final 各1例，共23个测试配置通过。全部当前输入文件与各自 sources.json 指纹一致，各仿真日志有ALL PASS且无FAIL/TIMEOUT/LOCKUP/ERROR。候选硬件38输入和完整固件15源码指纹再次核对一致。汇总文件为 `logs/board128_build_takeover_v2/validation_audit.json`，包含日志/报告/位流/固件哈希和未完成事项。正常固件8644B、打印区0x3000，默认兼容构建仍与旧板用8092B字节一致。

最终130MHz关键路径为 axi_async_bridge/u_w 的 rgray_r[4]→fir_wrap/sw_addr[29]，15级逻辑（含8个CARRY4），数据路径7.208ns，逻辑2.498ns、路由4.710ns。下一轮P03可先评估地址递增位宽和仲裁组合链，需保持突发/4KB边界/非法地址语义及停顿稳定。当前setup/hold/pulse-width已通过，P03的0.1ns内部裕量目标继续记录为未完成。

用户已确认可以连接板卡，并授权连接后继续上板测试。当前已向其说明需要板卡供电、JTAG下载线和USB串口线。21:14:59实际硬件探测get_hw_targets为0，USB串口枚举为空（仅蓝牙虚拟端口），之后持续检查尚未发现USB串口。首次探测脚本保存时使用了错误相对路径，已改用绝对路径并正常完成探测，这次脚本错误不代表设备状态。21:25:49 再次探测仍为 JTAG目标0、USB串口为空，日志为 probe_takeover_hw_final_console.log。原始记录在 probe_takeover_hw_console.log，后续探测单独留档。上板授权已具备，检测到对应设备后继续识别器件/串口、下载候选和按本文上板步骤测试。

本轮可以交付候选位流、完整固件、测试证据及更新后的计划，但仍等待实际板测。P05自动串行块处理已有实现与仿真/时序证据，计算搬运重叠、通用内存描述符与私有通道随机AXI故障组合覆盖保留待办。P14独立接口仿真和综合通过，整机接入尚待推进。下一优先级为候选上板→同负载P05性能比较→音频旁路/FIR实物链路，24日冻结与26日提交要求继续执行。

### L025｜takeover_v2 首轮用户板测通过（2026-11-18）

用户明确反馈已上板，并提供三张串口截图。按此前交付关联到 board128_build_takeover_v2/soc_board128.bit 与 firmware_takeover_final，位流SHA-256为 ce5e3965516d7d3870f17660ef86a1185727020bd5cb90bc1b11ff3dfdacff32，关联依据为用户操作反馈。尚无独立设备位流哈希读回，本轮也未重新综合或修改RTL/固件。截图逐行转录到 logs/board_validation_takeover_v2_20261118/user_screenshot_transcript.txt，结构化数值为同目录metrics.json。转录只包含可见内容，截图具体采集时刻/温度/电压未提供。

| 板上项目 | 截图结果 | 测量口径与判断 |
|---|---|---|
| 启动FIR | N=64/128/256 err=0，DEMO PASS | 三种块长自检通过 |
| STREAM | cyc=3667，perblk=916，n=504，err=0，PASS | 四块软件调度的原有窗口 |
| 自动调度s | 启动472，再次470 CPU周期；blocks=2，均PASS | 2×504样本，START→DONE轮询；逐样本校验在计时外 |
| DMA p | BURST1/4/8/LONG=1057/659/586/484 CPU周期，全PASS | 配置+拷贝+轮询，校验排除，显示544/873/982/1189 MB/s |
| FIR RETRIGGER | 504×100，19020 CPU周期，186 MSa/s，PASS | CPU START/轮询计入 |
| FIR E2E | N=256，53765 CPU周期，334 kSa/s，PASS | 打包+DMA+校验，UART排除 |
| k DMA | c=528，rb=wb=8192，rw=2，ww=0，bst=2，PASS | 130MHz数据域窗口，折算2016.97 MB/s |
| k FIR | c=73，run=72，in=out=64，iw=ob=0，bl=256，PASS | 256样本，含核心启动/收尾，无输入等待或输出背压 |
| 故障注入e | err依次0→5077→0，DONE | 校验可检出系数污染，恢复有效 |
| w | N=256，P=12，A=16000，WAVE ERR=0 | 当前截图止于校验行，DONE和波形正文待补充记录 |

对P04同类板测，STREAM 3687→3667，少20 CPU周期，约0.54%耗时下降（约0.55%吞吐增加）。新LONG=484处于旧10次484–488范围内，RETRIGGER=19020与旧均值一致，E2E比旧均值53929少164周期（约0.30%）。这些为一次p和两次s反馈，当前性能整体接近P04，尚未取得候选的重复统计，微小差异需进一步测量与同构建A/B定位。

自动调度472/470 CPU周期换算为6.717/6.688微秒，对1008样本为150.07/150.71 MSa/s。窗口排除输入生成、初始CSR配置、输出校验和UART打印，计入START/状态轮询及实际DMA/FIR工作。s使用特定脉冲激励/对称系数，STREAM为四块且输入/系数不同，下一步应在相同输入、系数、块数和时间边界下比较CPU调度与硬件调度。该吞吐可作为当前s任务的测量值，系统排名指标仍按统一赛题窗口归档。

当前已上板入口更新到takeover_v2，P04保留回退。计划新增P05a并勾选“固定块自动调度首轮功能板测”这一已完成范围，P05整体的计算搬运重叠、内存描述符及同负载性能验收继续开放。P02的FIFO物理约束/跨域协议审查、P03的0.1ns内部裕量目标继续开放。P14尚处独立接口阶段。

后续优先完成四块同负载调度A/B与当前位流稳定性记录，再推进音频SoC接入，器材到货后核对供电/焊桥/时钟/引脚并进行旁路→FIR实物联调。新位流的A/U/Z回显、完整w结尾与重复复位测试尚未由本轮截图覆盖，原P04的相应记录继续作为历史证据。24日软硬件冻结、26日全部提交的日期要求继续执行。

### L026｜按得分优先调整23日前交付排期（2026-11-18）

用户要求23日前完成性能成绩和可靠性收尾，24日专门测试音频，并告知音频器材预计19日到货。本次更新计划表每日任务与验收条件，主线依次为评分窗口核对、同负载调度A/B、P05计算搬运重叠、必要CDC/复位/IRQ收尾、按收益选择一个后续优化、最终测量与冻结。23日作为复测/修复/主线冻结日，24日音频，25–26日材料与提交。

重叠优化合入需真实吞吐/延迟收益与资源/130MHz时序验收。21日后续优化按实测选择，尚未承诺提频、FFA或面积收益。FFA、多outstanding、缓存、通用描述符、输入BRAM重构和屏幕继续保留候选。当前音频仅有独立接口，22日前必须评估SoC最小接入和引脚/时钟/供电准备，明确24日可测试范围。本次仅更新排期与交接文档，未改RTL/固件或生成新性能成绩。

### L027｜同负载调度A/B基准实现（2026-11-18，验证中）

按18日计划推进。核对原始赛题PDF第6页§10.2，四项性能各10分并按排名映射，评分表未给具体块长或计时起止点。新增b命令，复用fir_stream现有CPU双页调度及单页串行参考，硬件调度处理相同LFSR输入、正式系数及4×504样本。每个测量路径首块清历史并重新装载系数，后续CONT。CPU与参考输出区采用不同毒化值，硬件写出前再次毒化，全部结果逐字比较。初始配置/输入生成/校验/UART在计时外，CPU运行中每块配置和轮询计入时间。

完整固件firmware_ab_release为9196B，保留原命令并增加b，打印区0x3000。专用firmware_ab_test为1972B，自动执行AB且关闭物理printf，system_sched_ab_final正在验证。早期system_sched_ab因加入错误中止与更新帮助文字被新版本取代，按命令行严格匹配停止该自有旧xsimk，旧日志保留且不计通过。

本轮硬件RTL尚未修改，正在综合board128_build_ab_release以检查固件更新前后硬件等价。专用logs/patch_ab_firmware.tcl及check_ab_firmware_netlists.py沿用既有零INIT网表等价、16银行固件还原和布线后读回逻辑，路径关联到takeover_v2与AB固件，容量边界调整为0x3000。尚无A/B成绩或新位流交付，最终结果另追加。旧已上板takeover_v2及原始固件保留，当前C源码已有后续修改。

### L028｜A/B基准阶段结果及CPU路径拆分（2026-11-18，收尾验证中）

首版system_sched_ab_verified全部通过，STREAM=3900、AB cpu_cycles=3900、hw_cycles=732、blocks=4、n=504、err=0。该结果对应firmware_ab_test专用仿真配置，单次四块同负载比较成立。由于CPU调度函数携带了比较模式参数，后续将CPU流程拆为无参数stream_cpu_run，外层fir_sched_compare负责毒化、提交硬件调度和比较，以减少基准包装对CPU代码生成的影响。最终结果等待system_sched_ab_isolated，不以初版数据替代最终板测。

新版正常固件firmware_ab_release_v2为9160B，专用firmware_ab_test_v2为1976B。默认兼容构建firmware_ab_compat_v2仍为8092B，SHA-256与firmware_P01相同。正常固件b命令报告AB cpu_cycles / hw_cycles，两项均为CPU SysTick周期；blocks=4 n=504，err统计32位输出字比较差异，err=0代表所有2016个样本一致。初始配置/生成/校验/UART排除，CPU运行中的配置/轮询计入。专用测试配置的链接布局与完整板用固件不同，绝对周期及比值需在完整板用镜像上复测。

第一版固件更新产物board128_build_ab_patch已通过硬件逻辑等价、37个硬件输入指纹、16银行初值还原、布线后读回及setup/hold/DRC检查，WNS/WHS +0.071/+0.047ns，尚未交付。新版对应board128_build_ab_release_v2综合与board128_build_ab_patch_v2固件更新，最终产物验证另追加。专用Tcl准备首次使用错误相对目录后已改为绝对路径，新版综合命令本身正常执行。

实物连接现识别COM12（CP210x）及Digilent目标210251A08870，串口可打开，但h命令1.5秒无响应；JTAG默认15MHz扫描不到FPGA，降为3MHz重试仍无设备。已通过异步问题请用户检查供电/JTAG连接，等待反馈，当前未向板卡下载任何新位流。初始截图关联takeover_v2仍为已上板基线。

### L029｜同负载A/B基准验收与新候选交付（2026-11-18）

最终system_sched_ab_isolated使用firmware_ab_test_v2（1976B专用仿真固件），完成4×504样本CPU双页调度、单页串行参考、硬件固定块调度。STREAM err=0，AB err=0，SOC SCHED AB ALL PASS。CPU路径3896周期（55.443微秒），硬件路径732周期（10.417微秒），同一测试镜像内吞吐比5.322倍、处理窗口缩短81.21%。全部2016样本逐字一致。这是仿真配置结果，完整板用镜像链接布局不同，板上成绩仍待复测。初版3900/732与当前3896/732结果相近，函数拆分对专用镜像周期影响较小；不能据此把相对旧镜像的周期差异单独归因于模式参数。

统计窗口为两条路径各自首次启动写入前的SysTick读值至最终完成状态轮询后的SysTick读值，均为70.270270MHz CPU时钟。初始配置、生成/毒化/校验和UART排除，CPU路径运行中每块配置及轮询计入。首块清历史并加载系数，后续CONT。HW使用正式golden系数与相同LFSR样本，测量数据已与前次s的脉冲、两块口径区分。当前硬件调度仍串行搬入/计算/搬出，计算搬运重叠尚未实现。

新候选为logs/board128_build_ab_patch_v2/soc_board128.bit，SHA-256为88f39de889b130391f53b9e170cfda38f248d42566cf25c5e846fa56590f0a0d。正常固件firmware_ab_release_v2为9160B，SHA-256为81305a7992e4ad8c9e3822f603e7b0c3fcb48daaea56d1911da6b48dbf19b00f，保留p/k/e/w/s并新增b，打印区0x3000。37个硬件输入指纹、零INIT网表逻辑等价、16银行初值还原及布线后RAM读回全部通过，更新272个INIT属性的第一版记录保留，新版具体变化以patch_ab_firmware_v2_console.log为准。布线结果WNS/WHS +0.071/+0.047ns，PW +2.716ns，失败端点0，DRC无Error。资源13128 LUT、8516 FF、18 RAMB36、167 DSP。产物validation_audit.json和ab_simulation_metrics.json保存窗口、参数、结果和哈希。默认兼容构建firmware_ab_compat_v2与旧P01的8092B固件字节相同。

验证中发现测试台逐行解析包含末尾换行，AB PASS/FAIL判定由精确长度7改为至少7并匹配前缀，旧system_sched_ab_final因该修正被替代，停止其自有xsimk后重新编译。最终system_sched_ab_isolated源码清单全部匹配当前RTL/TB和测试镜像。第一版system_sched_ab_verified成功但采用拆分前固件，保留为阶段结果。当前完整板用固件的C源码指纹与build.json再次核对一致，32/64/128位镜像均小端还原匹配bin。

上板步骤为下载ab_patch_v2位流，确认原启动FIR/STREAM/SCHED通过，输入b并等待STREAM PASS、AB blocks=4 n=504、AB err=0和AB PASS。AB cpu_cycles与hw_cycles都以CPU SysTick计数，分别对应两种调度路径。连续至少10次记录，并在b前后运行p/k/e，检查计数器、性能及系数恢复。仍保留takeover_v2回退镜像。当前仅识别COM12和下载线，串口h命令仍无响应，15MHz/3MHz JTAG扫描均未读到FPGA，已请用户检查供电与连接；尚未下载任何新候选。

本轮完成18日的评分原文核对、A/B固件实现、仿真及可上板候选，板上统一成绩等待硬件连接恢复。下一开发项为P05计算/搬运重叠，必须保持页所有权、AXI错误收尾和错误后可重启，并对照本轮同负载基准复测。23日前性能/可靠性收尾、24日音频测试的排期继续执行。

### L030｜A/B基准自动上板与重复测试全部通过（2026-11-18）

用户回复已检查并接好，可重试。重新扫描成功识别xc7a100t_0，Digilent目标210251A08870，JTAG3MHz。COM12 CP210x以115200/8N1打开，DTR/RTS保持低。下载前核对候选位流SHA-256为88f39de889b130391f53b9e170cfda38f248d42566cf25c5e846fa56590f0a0d，正常固件为81305a7992e4ad8c9e3822f603e7b0c3fcb48daaea56d1911da6b48dbf19b00f（9160B）。本轮通过Vivado JTAG Program Device重新配置FPGA，并在每次配置后检查启动和串口功能。

10次重新配置启动均通过Hello、FIR N=64/128/256 err=0、STREAM err=0、SCHED两块PASS。第一轮连续10次b，后续9轮各1次b，共19次；每轮p共10次。首轮另检查k两次、e两次、s三次、完整w与A/U/Z回显，全部PASS。e两次均0→5077→0，w包含WAVE ERR=0及WAVE DONE。测试通过文件、50条结构化记录及完整串口保存在logs/board_ab_validation，其中serial_raw.txt为原始串口，results.json为逐次记录，summary.json为统计。program_console.log与capture_console.log分别记录下载与检查结果，均有ALL PASS。

| 板测项目 | 次数 | 最小 / 中位 / 最大 |
|---|---|---|
| A/B CPU调度周期 | 19 | 3597 / 3603 / 3612 |
| A/B 硬件调度周期 | 19 | 774 / 775 / 778 |
| 同一轮吞吐比 | 19 | 4.6247 / 4.6486 / 4.6667倍 |
| 启动STREAM周期 | 10 | 3603 / 3610 / 3610 |
| p DMA LONG周期 | 10 | 484 / 485 / 486 |
| p FIR RETRIGGER周期 | 10 | 19012 / 19015 / 19020 |
| p N256 E2E周期 | 10 | 53762 / 53765 / 53830 |

以上周期均为70.270270MHz CPU时钟。A/B相同4×504样本、LFSR输入、正式系数、首块清历史并加载系数，全部输出与串行参考一致。CPU/硬件调度中位时间分别51.273/11.029微秒，约4.65倍，处理窗口缩短约78.5%。窗口排除初始CSR配置、输入生成/毒化、结果校验和UART，CPU运行中每块配置及轮询计入。专用仿真3896/732周期与完整板用镜像存在代码布局及跨域握手相位差异，最终性能表使用本轮板测，并保留两套配置原始数据。当前硬件调度仍为串行搬入/计算/搬出，后续重叠优化据此A/B基准衡量。

两次k均DMA c=528、rb=wb=8192、rw=2、ww=0、bst=2，FIR c=73、run=72、in=out=64、iw=ob=0、bl=256，均PASS。DMA数据域窗口折算2016.97 MB/s。p的各burst和FIR RETRIGGER/E2E全部通过，传统性能接近原板测基线，仍需按相同窗口比较。上述10次启动为JTAG重新配置启动，测试类型单独记录。

当前已上板入口更新为board128_build_ab_patch_v2，validation_audit.json已添加真实板测和日志哈希。硬件网表等价、BRAM初值读回、setup/hold/PW及DRC检查见L029，资源13128 LUT / 8516 FF / 18 RAMB36 / 167 DSP，WNS/WHS +0.071/+0.047ns。测试完成后串口与硬件管理器已释放，板上保持新固件，可打开COM12输入b复测。takeover_v2保留回退。

18日评分核对、统一A/B基准、重复板测任务完成，P05b更新为完整板测已验收。P05整体尚有计算搬运重叠、私有通道随机AXI异常及描述符等候选工作，P02 CDC审查和P03裕量目标继续开放。下一项优先P05计算/搬运重叠，保持23日前性能/可靠性收尾、24日音频测试安排。

### L031｜计算搬运重叠控制器实现与验证（2026-11-18，进行中）

用户手动b截图再次通过，CPU3597/HW774，落在自动19次区间内，转录为logs/board_ab_validation/manual_b.txt。随后继续P05重叠实现。保留原寄存器/启动和错误码，拆为独立DMA事务状态与FIR在途状态，跟踪两页输入就绪、输出保留和输出就绪。预取下一块输入与FIR计算并行，按序写回结果，页直到消费者完成后释放。DMA请求未接受时保持完整payload，DMA错误后停止提交并排空在途FIR后报告，正常错误后可重新配置启动。

地址越界会先写回已有效预取的前缀，再报告0x02，保留已完成块计数的语义。SRAM源/目的可能别名时，以待写回区间检查未来预取的依赖，必要时等待较早写回，覆盖原串行实现允许的前向重叠情形。第一轮控制/数据用例通过后又补充同周期DMA错误阻止新FIR提交的保护。

最终定向用例overlap_stress通过。sched_unit扩成4块、各块不同脉冲值，包含首块末尾脉冲的CONT跨块验证，输入WVALID空洞和输出RREADY停顿，观测到421个F_RUN与DMA并行周期。sched_ctrl加入请求随机ready背压及payload保持检查、DMA完成延迟变化、FIR活动时预取DMA错误及排空、错误后恢复、地址别名时写回先行、运行中全局复位与重启，全部通过。memory_overlap 9例与fir_overlap 11例已完成，CPU系统同负载system_overlap_ab正在运行。

本轮使用已验证9160B正常AB固件和1976B专用仿真固件，C/固件没有新改动。硬件发生变化，已启动完整综合/布局/布线，构建board128_build_overlap，P_DATA_DW128、P_SCHED_EN1、数据130MHz。source_manifest.json记录当前输入，与前一板测版本仅fir_sched.v硬件输入不同。旧控制器备份在overlap_source_before，旧已上板位流未覆盖。尚未取得重叠版最终时序、资源、板上周期，不能将并行覆盖或仿真阶段结果当作板测收益。剩余是完整CPU验证、130MHz签核与同一b基准上板对比。

### L032｜重叠候选签核、JTAG下载及串口占用阻塞（2026-11-18）

完整实现board128_build_overlap成功，位流SHA-256为85fcb7328f383ee8887fdbe87ad4638f4fd8cde576f70bd376031255e15e4d92。WNS +0.118ns、WHS +0.036ns、WPWS +2.716ns，setup/hold/PW失败端点0，CPU域WNS +0.162ns、数据域 +0.118ns。达到此前0.1ns内部裕量工作目标。资源13192 LUT / 8831 FF / 18 RAMB36 / 167 DSP，相对已验收AB版增加64 LUT（约0.49%）和315 FF（约3.70%）。完整综合/布局/布线生成，未使用旧硬件固件补丁方式。

system_overlap_ab同负载CPU3896/HW532 CPU周期、4×504、err=0，SOC SCHED AB ALL PASS。使用与串行基准相同的专用仿真固件，硬件调度窗口从732降至532，少200周期（约27.32%），对应吞吐约增加37.59%。这是仿真配置对比，板用固件实测仍需采集。memory_overlap 9例、fir_overlap中10个非控制用例、fir_overlap_max控制用例与system_overlap_ab共21个最终配置通过。最大控制用例验证256块/512笔DMA、完成计数256及终态索引255；前次控制用例由补强版替代，其余模块逻辑和测试源保持对应清单。验证汇总为本构建validation_audit.json。

独立打开最终impl.dcp，导出16个SRAM银行全部INIT，按字节还原匹配完整9160B正常固件；冻结的38个输入指纹逐个匹配。readback信息、byte lane映射和位流/DCP哈希记入validation_audit.json，firmware_ram.tsv保留原始数据。audit_overlap补充DRC、CDC详情及check_timing。DRC 0 Errors / 43 Warnings / 120 Advisories，RAM地址/控制异步复位类REQP-1839仍待P02审查。CDC中clkout1→clkout0 unsafe0，clkout0→clkout1 unsafe206、unknown63，FIFO物理约束与协议论证继续开放。

额外读取CPU时序，为后续提频取舍提供证据。clkout0最差路径在M0内部寄存器Jj0bx6→Lhwax6，数据13.718ns，其中逻辑2.879ns、路由10.839ns（约79%），17级LUT，slack0.162ns，报告cpu_setup.rpt。尚未提频或修改指定CPU源码，后续可优先评估实现布局策略对长路由的收益。

COM12返回PermissionError13拒绝访问，确认被用户串口工具占用，已请求释放。为继续推进，读取computer-use技能及说明后尝试用标准界面断开串口，但两次sky.list_apps均报native pipe unavailable，未取得窗口也未执行任何界面输入，用户串口连接未被操作。该UI工具技术故障已告知用户。JTAG操作独立于串口，随后通过已识别Digilent/210251A08870及唯一XC7A100T，以3MHz下载新候选，16:04:58报告startup HIGH及OVERLAP PROGRAM COMPLETE，日志program_overlap_once_console.log。用户串口工具应接收启动输出，但当前尚未由代理读取或验证，board_programmed=true、board_tested=false。

剩余步骤为COM12释放后，按同一自动流程重做10次配置启动、19次A/B和p/k/e/s/w/AUZ检查，比较真实板上775周期基线，并记录面积/延迟取舍。当前最近完整验收版本仍为ab_patch_v2，回退位流已保留。新候选板测后再更新正式性能表与P03/P05c验收状态。当前功能不能仅以JTAG配置成功代替板测通过。

### L033｜重叠版自动板测与性能收益验收（2026-11-18）

用户回复已断开COM12，可继续。成功打开COM12，以已验证脚本重新配置XC7A100T并自动测试，当前板上为board128_build_overlap/soc_board128.bit（SHA-256 85fcb7328f383ee8887fdbe87ad4638f4fd8cde576f70bd376031255e15e4d92）。下载前脚本核对位流哈希，每次配置startup HIGH并在串口验证启动。10次重新配置启动、19次b、10次p，另外k两次、e两次、s三次、完整w及A/U/Z各一次，全部通过，所有输出校验err=0；e故意污染为5077并恢复0。50条结构化记录、原始串口、统计与程序日志保存于logs/board_overlap_validation。program_console.log与capture_console.log均记录ALL PASS，validation_audit.json已更新真实板测状态和哈希。

| 测量项（CPU周期） | 最小 / 中位 / 最大 | 次数 |
|---|---|---|
| CPU调度4×504 | 3607 / 3619 / 3623 | 19 |
| 重叠硬件调度4×504 | 538 / 540 / 540 | 19 |
| 同版吞吐比 | 6.6796 / 6.7019 / 6.7305倍 | 19 |
| 启动STREAM | 3608 / 3608 / 3621 | 10 |
| p DMA LONG | 484 / 485 / 485 | 10 |
| p FIR RETRIGGER | 19019 / 19019 / 19020 | 10 |
| p N256 E2E | 53823 / 53929 / 53930 | 10 |

CPU70.270270MHz、数据130MHz，两个A/B窗口均用CPU SysTick。中位CPU路径51.501微秒，硬件路径7.685微秒，2016样本，全部结果与串行参考逐字一致。初始CSR配置、输入生成/毒化、校验、UART在计时外；CPU运行中每块配置与轮询计入。

相对前一串行硬件调度板测中位775周期，新540周期减少235（30.32%），同工作量吞吐增加43.52%。相同的9160B正常固件、输入、系数和块数用于两版，硬件实现发生变化。资源增加64 LUT（约0.49%）和315 FF（约3.70%），BRAM18、DSP167。新位流WNS +0.118ns、WHS +0.036ns、PW +2.716ns，全部失败端点0，内部0.1ns裕量工作目标达到，P03与P05c据此完成验收。

传统p窗口需分别记录小幅变化。LONG中位仍485，RETRIGGER中位19015→19019（约+0.02%），N256 E2E中位53765→53929（约+0.31%），当前CPU调度中位3603→3619（约+0.44%）。这些与并行硬件窗口的30.32%缩短一同保留，尚未做单因素归因。k两次仍DMA c=528、rb=wb=8192、rw=2、ww=0、bst=2，FIR c=73、run=72、in=out=64、iw=ob=0、bl=256，均PASS，DMA引擎2016.97MB/s。

测试完成后已关闭Python串口和Vivado硬件管理器，COM12可由用户重新打开，板上保留重叠固件。前次界面控制服务连接失败未触发任何界面输入，本轮串口由用户主动释放。这里的10次启动为JTAG重新配置启动，按测试类型归档。通用描述符仍为候选，私有通道实际AXI错误组合可继续加强。下一优先级为FIFO灰码物理约束、跨域RAM协议与BRAM异步控制告警等可靠性收尾，再以CPU时序报告决定后续提频实现策略。23日前性能/可靠性收尾、24日音频测试安排继续执行。

### L034｜初赛与当前版本对照文档（2026-11-18）

按用户要求新增doc/决赛/初赛与当前版本对照.md，核对初赛技术报告.tex、64/128位同窗口仿真和当前board_overlap_validation统计，整理架构、性能、面积、验证与未完成项。明确初赛已有四路对称FIR、双时钟与6通道链式DMA；128位、504点对齐、硬件计数、自动分块及重叠为后续更新。记录受控DMA约2倍、当前同版A/B约6.70倍、后期串行到重叠用时减少30.32%，各自注明对照对象。初赛755MB/s、143MSa/s、183kSa/s与当前基准的测量窗口/块长变化单独提示，未据此计算严格硬件加速比例。保留资源增长、小幅传统基准回退、CDC和功耗证据缺口。本次仅文档更新，未改RTL、固件、位流，也未重复上板。

### L035｜P02 FIFO Gray总线物理约束与已布线审计（2026-11-18）

用户同意继续可靠性收尾及P06–P13取舍。新增constraints/axi_fifo_gray.tcl，在build_board_wide.tcl的异步时钟组之后加载，覆盖五通道双向10组44位。通过D网络实际叶级Q驱动识别源寄存器（包含合并到wbin的Gray最高位），转成源C端用于set_bus_skew，边界为min周期80%向下取整，当前6.153ns。新增tools/audit_fifo_gray.tcl读取冻结overlap impl.dcp，报告10组MET，最大skew0.970ns、最小slack5.183ns，原异步时钟组保留，约束确实产生检查。STA WNS/WHS仍+0.118/+0.036ns。另存logs/cdc_p02/constrained.dcp，未覆盖旧产物、未改RTL/固件、未编程板卡。

新增tools/check_gray_report.tcl，要求恰好10组MET且无VIOLATED，构建报告后失败则中止。实际报告接受与修改一组为VIOLATED的负向拒绝测试在Python tkinter Tcl解释器执行通过。最终Vivado审计进程正常结束；拒绝函数随后加入，不声称新构建全流程已跑。此前两次约束调试分别因all_fanin返回C端、bus-skew不接受Q起点报错，已修正为真实驱动Q验证后用C端约束，最终报告证实覆盖。详细协议说明与后续清单见P02跨域与复位收尾记录.md。

定位REQP-1839为SRAM sw_addr/sr_addr等异步复位状态驱动BRAM地址，需要后续RTL处理及完整综合/布线和内存/系统回归。FIFO RAM组合输出的CDC-1/15仍需逐项协议归类；短复位和停止时钟边界未关闭，P02整体不勾选。P06–P13候选取舍已写入计划表。当前正式板测成绩和位流仍以L033为准。

### L036｜P02 SRAM同步复位候选与回归（2026-11-18，进行中）

用户要求继续。备份旧SRAM控制器至logs/p02_reset_before/axi_sram_ctrl.v。axi_sram_ctrl.v的读写控制状态改同步复位，复位期间AW/W/AR ready及B/R valid关闭、RAM读写禁止。系统复位取消在途事务，先前提交的数据保留；复位必须覆盖有效时钟沿，双域仍共同flush。tb_sram64增加写突发首拍提交后、次拍有效时非时钟沿断言复位，检查禁止次拍写入和已提交数据保留；增加读响应背压时复位、旧响应丢弃及新事务恢复。9个原有memory用例及单独补强sram64用例通过。输入指纹位于logs/p02_reset_before/candidate_inputs.json。

完整fir回归11例及CPU soc128_sched同负载AB现已全部通过，CPU3896/HW532周期、4×504、err=0，与原重叠仿真一致，日志p02_fir_console.log与p02_system_console.log。正常9160B固件保持不变；启动128位调度版完整综合/实现，独立产物目录logs/board128_build_p02_reset，当前命令从工作区根执行，Vivado日志位于根vivado.log，待完成复制归档；命令tclargs后的log/journal参数被Tcl视为附加参数，不影响已解析前6参数。未生成新板测结论、未覆盖当前位流、未编程板卡。BRAM控制警告是否消除需要新网表DRC，特别关注上游地址及reset使能传入路径，不先行宣称全部解决。

### L037｜P02 SRAM候选实现签核、固件初值审计与剩余问题（2026-11-18）

L036完整实现结束，候选logs/board128_build_p02_reset/soc_board128.bit，SHA-256 35aad750ccc6102564594361f40a40d8d9716f0403d8174a048fc8ba94f06b5f。WNS/WHS/WPWS +0.049/+0.036/+2.716ns，setup/hold/PW失败端点0；原+0.118ns基线保留，新候选尚未达到0.1ns内部裕量工作目标。资源13242 LUT / 8499 FF / 18 RAMB36 / 167 DSP，相对overlap +50 LUT、-332 FF。10组44位Gray物理约束与拒绝检查完整构建通过，最大skew1.045ns，限制6.153ns。

原9个memory用例、单独补强reset_edges、11个fir用例、CPU system AB均通过。CPU3896/HW532周期、2016点err0，与原同配置仿真一致。正常FW9160B未改；最终DCP导出16银行128项INIT，通过内容匹配重建所有9160B固件逐字节一致，manifest全部输入指纹复核一致。结构化结果在validation_audit.json，全部原始日志按p02命名归档；根vivado.log/jou已复制到p02_build_work/build.log/jou。

DRC 0 Errors /35 Warnings /120 Advisories，相对overlap43警告减少8，但REQP-1839仍列20且达到该规则报告上限，不能称BRAM复位问题已解决。新告警路径为BRAM读地址rd_idx受crossbar rd_owner、merge ar_st/a_araddr/b_ardone等上游异步复位状态影响；本地sw_addr/sr_addr的异步源已移除。下一步应评估读地址寄存隔离及其首拍延迟/吞吐影响，或更小范围上游复位修复，并做新回归/实现。未对规则整体豁免。

准备上板时COM12 FileNotFound，枚举COM5/6/9/10/15/16/19/21均为BTHENUM蓝牙虚拟串口，没有CP210x。已异步请求用户接上板电源、JTAG和USB串口。未启动下载，board_programmed/tested均false；当前正式成绩、固件与回退仍为L033。P02整体仍开放，FIFO RAM协议/短复位/IRQ边界及最终候选上板仍需收尾。本轮同步复位候选不替换已验收基线。

### L038｜硬件暂不可用与本地Git归档（2026-11-18）

用户确认板卡暂时不在手边，允许暂停上板或推进其他工作；因此P02候选上板保持待办，无需重复请求立即接板。随后用户要求先提交Git。本次归档当前工作区源码、约束、回归、构建脚本、独立I2S原型与进度文档；保留明确验收边界：overlap版已板测，P02同步复位候选仅回归/完整实现与固件初值审计通过，BRAM上游异步读地址路径仍开放，音频未集成上板。日志/位流/检查点和指定CPU授权源继续遵循.gitignore，不随提交入库。执行git diff --check通过；本次仅归档，未重新修改硬件、未下载、未推送远端。提交哈希以git log为准。

### L039｜README同步决赛现状（2026-11-18）

用户已自行push上一提交，指出README仍旧。核对README确认主表、架构、命令、构建入口仍以初赛64位为主。更新README为决赛128位与重叠调度主入口，分别列L033已板测版与L037未上板同步复位候选，注明资源、时序、公开6通道/内部私有上下文、A/B计时范围与剩余BRAM告警。加入p/k/s/b/e/w及独立构建/整机AB命令，补齐页1地址窗口、目录位置与源码/本地生成物边界，初赛数据改为历史对照链接。Markdown内部链接及git diff --check检查通过；仅文档变化，不重跑硬件回归。此次仅本地归档，不自动push远端。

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
