# BASELINE 与工作日志

最后更新：2026-11-24。用途：新 AI、新会话和队友从本文件恢复项目状态；**先读本文件，再读 [优化计划勾选表与实施交接](优化计划勾选表与实施交接.md)**。后续工作在本文件末尾追加日志，更新当前基线摘要，历史记录不删除。

最新安排（L077，2026-11-24）：用户确认11月26日以L054纯串口展示，音频只在报告/PPT中列扩展计划与已完成准备；等模拟转接线到货后再做采集/出声/FIR听测。音频V7已完成离线签核及首次板上数字检查，启动TX欠载4、三段稳态增量0，但模拟未验收。当前已停止音频并JTAG恢复L054，启动/p/k/b/e均通过，COM12已释放，SPI Flash未写。原V7数字测试证据保留logs/board_audio_1124_v2，恢复证据logs/board_audio_1124_restore_l054。


最新材料入口（L081，2026-11-24；排期L075，硬件及展示安排L077）：用户确认11月26日只交材料，允许继续优化至12月3日，演示视频可纯串口、12月3日前完成。旧24日晚开发硬截止撤销，历史日志不删除。当前报告按50页初赛底稿整合，并经L078全文措辞及L079术语、图文排版修订为49页完整报告，替代L072的13页压缩版；完整项目PPT提纲（依据赛题≤15页总计，原18页建议撤销）及串口视频脚本已准备，对应Word、PPT文件制作、两类视频验收及完整源码提交包仍待完成；提交物逐项状态见[决赛提交物清单](../../提交/决赛提交物清单.md)。用户自行接线，期间不操作JTAG/串口。用户说明JP2接线自己有把握、电源为数控可调，不再重复追问针1；实际5V设置、接线/上电及音频实测仍待完成。材料入口见[新排期](11月26材料与12月3演示安排.md)、[创新点与PPT提纲](从初赛到决赛的创新点与PPT提纲.md)。

最新音频进度（L071，11月23日）：V7已完成CPU71.724138MHz/数据130MHz的全量实现、功能回归、最终CDC/IO/载荷/INIT审计，并生成独立音频候选 `logs/audio_release_master130_v7/soc_board_audio.bit`（SHA256 `89c7ac2419f2ea28a0db831331331727ab4ca485769c391e097b547b189f6123`）。尚未下载或实物验收，P14总项不勾选。音频候选关闭scheduler、与CPU共享一套四路FIR；评分L054及原冻结包保持不变。用户已恢复板卡，17点L054复连全命令验收通过；现正由用户准备ADC/DAC接线；用户确认JP2接线自己有把握，使用数控可调电源，实际5V设置和接线完成/上电仍未验收。详见[音频SoC候选收敛与交接](音频SoC候选收敛与交接.md)及[逐针接线表](音频V1引脚与时钟核对.md)。

最新进度入口：11月23日最终复测与性能镜像冻结已完成（L064），正常镜像仍为同一L054，性能冻结包logs/release_final_20261123_v1；首次系数N256窗口本轮中位7.264μs，保留系数7.222μs，详见[23日性能冻结与24日截止清单](23日性能冻结与24日截止清单.md)。下述L054原19日验收统计保留历史，不把较好旧中位替代本轮结果。

最新进度入口（2026-11-19，P09 71.724MHz验收完成，L054）。当前交付并已恢复到板上的正常位流为 `logs/board128_build_p09_cpu71_eco/soc_board128.bit`，SHA-256 `cd493933d9f374a2bffe151ba2759d53fdd44435b01c832f83f35a42d25ce1b5`；正常固件 `logs/firmware_p09_cpu71/fw.bin`，9168B，SHA-256 `a19783b66463071b605c4f694710c7913b8a7d3559f5e14150ac13ca17949c5f`。CPU 71.724138MHz（相对L044 +2.07%），数据域仍130MHz，四路FIR不变。该版本是已审计的局部clock/INIT ECO，不冒称全量新综合；网表/源差异证明及最终STA/CDC/INIT审计见L052–L054。正常版10次启动、19次A/B、10组p及所有演示通过；同频延迟版另10次启动/20个N256块全部误差0，随后正常版全功能恢复复检通过。连续2016点中位7.682μs，DMA引擎2016.97MB/s，预配置后N256 CPU窗口中位7.222μs。资源12924 LUT/8876 FF/18 RAMB36/167 DSP，WNS/WHS +0.035/+0.036ns，内部+0.1ns未达。旧L044与overlap保留回退；72.222MHz全新实现最终−0.110ns、36个setup失败，未采用。

当前固件参数为 `-SchedDemo -PrintBase 12288 -CpuHz 71724138`，当前正常固件firmware_p09_cpu71（9168B），历史正常firmware_ab_release_v2和专用仿真firmware_ab_test_v2保留。调度RTL仍为已完整实现的重叠版fir_sched；当前CPU71基于L044冻结布线的局部clock/INIT ECO，完整证明与复核见L052–L054。旧串行控制器源码位于logs/overlap_source_before/fir_sched.v，已验收ab_patch_v2与takeover_v2位流保留回退。当前AXI双域P02验收完成；音频SoC接入及未来新增时钟域的CDC/复位审查尚未完成。

最新排期以L072和本文件首段为准：24–26日优先完成当前报告/PPT内容，26日提交材料；候选优化与音频实物继续至12月3日，视频可纯串口、无需等音频。L054和11月23日统计继续作为正式材料基线，V7离线签核/位流已完成但未上板。原11月23日安排保留在历史日志中，不再作为24日晚强制停工依据。

最新A/B及独立延迟板测已完成，当前入口与成绩以首段及L054为准。L027–L029保留仿真、候选构建和当时连接未恢复的过程记录。

历史开发状态（21–22日出差期间离线收尾，详见L062–L063）。P10两种实现及一次限定clock优化最终均时序失败，本轮未采用；默认rounder已字节级恢复，候选仅保留在独立sim/model中供等价测试，P10总项不勾选。已核对L054原manifest中37个硬件RTL/XDC当前全部匹配；新增音频/测试文件未接入主线，构建工具修改不包含在这37项内。L054仍按L052–L054已验证clock/INIT ECO重建，不能把全量构建当作同一位流。音频单样本/四路连接层及完整串行链路离线仿真已通过，尚无SoC接入、引脚/CDC物理签核或实物验收。用户21–22日出差无板，离线工作先行，23日性能可靠性复测冻结、24日音频安排保持。

初赛到当前版本的更新与性能对照见 [初赛与当前版本对照](初赛与当前版本对照.md)，区分初赛报告、受控仿真、当前板测和后期版本间收益。

## 当前提交与开发规则（2026-11-24更新）

## 当前排期（2026-11-24用户更新，优先于下文历史日程）

11月26日交材料，优化可继续至12月3日；演示视频在12月3日前完成即可，可只有串口，不依赖音频。本轮材料采用L054已验收统计，音频V7单列候选。原“24日晚全部开发停止”不再适用。详见[最新材料与演示安排](11月26材料与12月3演示安排.md)。


## 原提交硬截止规则（2026-11-16历史，已被上述新安排替代）

以下保留旧要求作为过程记录，不再约束当前开发停止日期。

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

当前代理继续实现。P01/P04、P05重叠调度与当前范围P02已验收；下一步补齐P00c评分计时，再择优实施一个性能/面积机会项。24日音频安排保持。所有实验状态和失败记录在末尾日志保留。

## 2. 历史已上板基线 B128-N504（当前版本见首段及L054）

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

该历史版本当时的限制：数据域时序刚过线；复位/IRQ/格雷码约束及 FIFO 跨域数据需继续审查；没有硬件性能计数器；新版 w / A-U-Z 已获用户确认通过（未附完整日志）；没有功耗测量、CPU 提频、实时 I²S。新增板测通过并不改变原有仿真日志中 UART 阶段未完成的事实。

## 3. 早期三种性能口径（后续对齐见L045–L054，禁止混用）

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

### L040｜P02同步复位版完整自动上板验收（2026-11-18）

用户确认已接入FPGA并授权测试。COM12识别为CP210x（VID:PID10C4:EA60），DTR/RTS均false，115200 8N1。复用已验收capture/program脚本，独立目录logs/board_p02_validation；核对候选位流SHA后打开串口，再通过已识别Digilent210251A08870/唯一XC7A100T、3MHz JTAG下载。程序与采集进程均正常结束ALL PASS，串口和硬件管理器已释放。50条结构化记录及原始串口、统计和程序日志归档，validation_audit.json更新真实板测状态、日志哈希，冻结输入指纹重新全部核对一致。

10次JTAG重新配置启动（非断电冷启动）、19次b、10次p、2次k、2次e、3次s、完整w及A/U/Z各一次全部通过；故障注入两次均0→5077→0。两次k均DMA c528/rb=wb8192/rw2/ww0/bst2，FIR c73/run72/in=out64/iw=ob0/bl256，与旧版一致。

| CPU周期窗口 | 最小 / 中位 / 最大 | 次数 |
|---|---|---|
| CPU调度4×504 | 3616 / 3621 / 3629 | 19 |
| 硬件调度4×504 | 538 / 539 / 540 | 19 |
| 启动STREAM | 3617 / 3617 / 3629 | 10 |
| DMA LONG | 484 / 485 / 486 | 10 |
| FIR RETRIGGER | 19019 / 19021.5 / 19028 | 10 |
| N256软件E2E | 53830 / 53937 / 53951 | 10 |

A/B配对加速比中位6.718倍，CPU/HW中位时间51.530/7.670微秒，共2016点，所有输出逐位一致。窗口沿用L033定义。相对旧overlap板测CPU中位+0.055%、HW中位-0.185%、LONG不变、RETRIGGER+0.013%、E2E+0.015%。区间重叠，不对微小变化做单因素归因，不宣称新性能收益。此次主要完成本地同步复位修复及Gray物理约束后的板级回归验收。

当前入口更新为board128_build_p02_reset，SHA35aad750ccc6102564594361f40a40d8d9716f0403d8174a048fc8ba94f06b5f。资源/STA和原始告警沿用L037；+0.049ns通过但低于旧+0.118ns及内部0.1ns目标，旧版保留回退。P02仍不勾选，上游crossbar/merge异步状态驱动BRAM读地址和FIFO RAM协议边界继续处理。上板命令回归未代替在途物理复位试验。README、计划和对照入口同步最新验收状态。

### L041｜P02上游同步复位及FIFO压力验证（2026-11-18，进行中）

用户要求继续。为避免给每次SRAM读增加首拍延迟，先评估将直接参与BRAM读地址路径的axi_crossbar/axi_merge64/dma6本地事务状态统一改为同步复位，数据握手逻辑和运行周期保持。旧源备份logs/p02_upstream_before。域复位必须跨过有效时钟沿，系统复位同时flush两域及所有主从，指定CPU核未改。10个memory回归通过（新纳入crossbar）；merge新增读响应背压复位与AW已接收/W未到时复位两例通过；DMA wide中途复位改为非时钟沿断言避免测试竞争。补强crossbar用例检查读响应停顿期间复位断言不会在时钟沿之间改变rd_owner、复位后无旧响应、新主机可重取所有权，单独回归通过。

新增tb_async_fifo，异步10ns/14ns时钟且边沿不重合，4/8/16深度，各三轮随机push/pop、满空/回绕、两次满FIFO双域复位flush、末轮完整排空，模型逐条顺序比较并检查Gray相邻值单bit变化，全部通过（memory_p02_fifo_depths）。使用顶层同类按域两级释放同步器；测试不代替物理亚稳态分析。未改FIFO RTL。后续回归入口纳入async_fifo和crossbar。

上游候选正在board128_build_p02_upstream做综合，正常9160B固件不变；计划先检查新网表RAM异步驱动再决定是否布局布线，避免先花时间做无效实现。脚本logs/p02_upstream_work/check_synth.tcl已准备REQP-1839及RAM地址/使能/WE扇入异步寄存器清单。当前尚无新网表签核或板测结论。板上和正式入口保持L040同步复位版；源码已是后续候选，不可与L040位流混称同版本。

### L042｜P02完整BRAM控制路径同步复位候选（2026-11-18，进行中）

第一阶段上游综合与结构审计完成（board128_build_p02_upstream），13240 LUT/8473 FF/18 BRAM/167 DSP为综合数值。Crossbar/merge/DMA本地异步状态已移除；新审计显示顶层DMA路由dm_r/w状态及FIR wrapper页/地址/计数等也驱动BRAM控制，总异步源条目200。REQP-1839仍达到规则上限，未放行，也未对规则豁免。

继续把soc_top_dual64的DMA路由always块与fir_wrap六个本地always块改为同步复位。顶层CPU/数据域两组复位同步器的异步置位/同步释放保持原样，指定CPU源码不改，FIFO RTL不改。不增加数据流水级或读写响应周期。旧两个文件补存于p02_upstream_before。三深度FIFO压力测试又加入epoch不同数据标记避免旧数据相同值掩盖错误，memory_p02_fifo_epochs通过。

新增tools/check_bram_reset.tcl并接入完整构建综合后检查：BRAM地址不允许任何异步复位FF驱动；使能/WE仅记录允许的rst_dat_s2第二级域复位抑制源，其余异步来源报错中止。允许项不做DRC waiver，仍须在最终协议/复位行为审查中说明。reset_n关闭SRAM读写使能，地址和写payload均应由同步状态产生；不得以此检查代替功能及最终实现签核。

启动11项memory（包含FIFO/crossbar）、11项FIR、CPU同固件AB和完整128位调度版构建board128_build_p02_domains，输入指纹在source_manifest.json。日志p02_complete_memory/fir/system_console.log与p02_domains_work/build.log。正常9160B固件保持不变。当前仍在回归/综合，不声称候选已签核或已板测；板上入口继续L040。后续优先检查结构拒绝条件、最终STA/DRC/CDC与同负载板测，P02继续开放。

### L043｜P02寄存提交、持续时钟与严格零异步RAM控制候选（2026-11-18，进行中）

复核AMD UG473（v1.14，第28页）要求全部BRAM端口输入满足相对时钟的setup，不能仅凭“复位抑制”分类认为EN风险关闭。撤销L042结构检查对18个域复位使能来源的允许项。L042 domains实现已主动停止，NOT_RELEASED.txt标明中间候选、未上板；其CPU AB3896/532、2016点误差0与模型结束时刻7646312625ps已通过，保留为无提交级的对照。后续commit初始构建也在加入板级时钟修复时停止，未作为发布产物；两次停止均未影响L040板上运行。

SRAM写入新增已接受W的地址/数据/strobe及valid寄存提交级；复位禁止新接收，但复位首沿可完成此前已经接受的写入，不能写入下一笔未接受W。B最早在提交沿被握手，CPU/DMA写后读语义保持，正常总线响应不额外插拍。SRAM读使能改由同步状态/握手条件产生，不再由异步reset_n直接门控；复位期间允许不可见的读保持寄存器更新，RVALID仍关闭。

128位FIR输出同样增加寄存提交级，F_DRAIN等到最后一笔RAM写提交才置DONE/清busy；64/32位路径保持原行为。预计128位每块额外1数据周期完成延迟，实际CPU与硬件调度影响须实测，不降低四路核峰值。P01计数定义仍是START→最终out_fire，不计提交排空周期；计数器在F_DRAIN停止周期计数，延迟到提交后冻结，故c/run定义不变，不能混称完整DONE延迟。

板级按钮复位与MMCM复位解耦，clockgen reset_n接常1，按钮仍通过reset_n & LOCKED复位SoC。这样在逻辑复位期间时钟持续运行，同步清空和已接受写提交可完成，启动仍由LOCKED门控。新增tb_board_reset使用真实MMCME2/BUFG模型，验证按钮保持时MMCM可锁定、两域时钟持续、两域/FIFO清空、非时钟沿释放同步及再次复位恢复，system_p02_commit_clock通过。该测试不是独立丢失外部振荡器的故障恢复承诺。

新测试补强：SRAM最后W已接受但B未消费时复位，检查已接受数据保留、无旧B；FIR DONE断言后直接检查最后一个BRAM字已更新，避免CSR读取延迟掩盖过早完成。memory_p02_commit_final 11例、fir_p02_commit_final 11例均通过；CPU AB仍在system_p02_commit_final_ab运行。严格check_bram_reset禁止全部RAM地址/EN/WE扇入异步复位FF，不安装任何waiver或允许项；用仅剩使能例外的domains综合网表做新反向拒绝测试，运行中。

最终完整构建board128_build_p02_final已启动，源指纹在source_manifest.json，9160B固件未改。需要严格综合结构检查、最终结构/STA/Gray/DRC/CDC、BRAM INIT核对与重复板测全部完成后再替换L040，当前不宣称P02完成。官方依据：https://docs.amd.com/api/khub/documents/9gZGbqBxtlKXxBfkBt~lAg/content 。

### L044｜P02最终交付验收与板上基线替换（2026-11-19）

**结论：L043候选已完成完整实现、审计、回归及自动板测，当前范围P02可以勾选。** 四路FIR数学路径、128位数据面、70.270270/130MHz及9160B固件不变。板上已替换为p02_margin；L040与L033保留回退。

实际改动：crossbar/merge/DMA及顶层路由、FIR wrapper的本地事务状态改同步复位；SRAM及128位FIR输出用寄存的地址/载荷/有效提交RAM；FIR新增F_DRAIN，最后RAM提交后才DONE。按钮只复位逻辑，MMCM持续运行，启动仍等LOCKED。SRAM允许复位首沿提交此前已接受W，但不能接受后续W；内存不清零，旧响应丢弃。FIR每块多1个数据域提交周期，P01 c/run仍截至最终out_fire，不含F_DRAIN，不可当完整DONE窗口。未改指定CPU核，未做FFA/提频/缓存/多outstanding/IRQ-WFI。

验证范围：11个memory配置（含FIFO）、11个FIR、1个CPU整机A/B、1个真实MMCM板级复位，共24个回归配置通过。FIFO用6组深度/时钟比例实例，覆盖写快、读快、同频异相、随机停顿、满空/回绕、满FIFO复位、epoch隔离和最终排空；日志memory_p02_fifo_ratios替换memory_p02_commit_final中的旧FIFO结果，其余10例保持。FIR及CPU分别见fir_p02_commit_final、system_p02_commit_final_ab；CPU3896/HW532周期、2016点err=0。system_p02_final_clock含真实MMCME2/BUFG、按钮保持/释放/再次复位，以及模型2ns短脉冲恢复。2ns是RTL模型覆盖，不是板级最小脉宽实测；独立停钟/单端复位不在验收范围。

最终实现：12924 LUT、8876 FF、18 RAMB36、167 DSP；WNS/WHS/WPWS +0.045/+0.036/+2.716ns，setup/hold/PW失败0，CPU组WNS +0.324ns。内部0.1ns目标尚未达到。基础final实现WNS为0.000ns，improve_board_margin对相同RTL/固件做一次布线后clock_opt/hold_fix，临时0.100ns用户setup uncertainty在签核前恢复0.000；器件本征jitter/phase uncertainty保留，工作时钟未变。最终选择margin位流。

严格check_bram_reset覆盖全部18个BRAM的ADDR/EN/WE扇入，无异步复位FF来源，不设例外/waiver。最终DRC无REQP-1839，独立完整报告0 Errors、19 Warning violations、120 Advisories（与write_bitstream的18条warning消息计数不同）。仍有既有布局/DSP流水提示；综合读取旧XDC有2条unsupported-if critical warning，构建在综合后显式设置实际时钟网络CLOCK_DEDICATED_ROUTE，不能将所有工具阶段写成零告警。负向测试p02_bram_negative及p02_commit_negative分别正确拒绝旧地址源与18个复位使能来源。

CDC：10组/44位Gray约束全MET，最大实际skew1.290ns，限制6.153ns。最终报告归类2128行FIFO载荷、15行指针同步、2行IRQ同步，无未归类项；这是报告行数，不是独立信号数，更不等于report_cdc不再报告协议跨域。audit_fifo_payload在私有只读检查点reset_timing后重建原始时钟，避免clock_groups覆盖max_delay：5通道全部通过，CPU→数据预算12.307ns、反向22.769ns，最小slack5.605ns、最大载荷delay6.735ns。未写回DCP/bit、未放宽正式STA；每次新实现须重新审计。报告logs/p02_margin_payload及p02_margin_work/cdc_classification.json。IRQ保持到清除的既有电平协议及源寄存/目标同步审查通过，完整ISR/NVIC/WFI仍未实现。

固件初值：16 SRAM bank逐个重建全部INIT，9160B逐字节一致；source_manifest硬件输入指纹与当前文件完全匹配。最终位流 `logs/board128_build_p02_margin/soc_board128.bit`，SHA-256 `f5c67d758d093b93661c26dad8005fa8478b4fed671d4feb76655faf199d618d`。固件 `logs/firmware_ab_release_v2/fw.bin`，SHA-256 `81305a7992e4ad8c9e3822f603e7b0c3fcb48daaea56d1911da6b48dbf19b00f`。签核索引为该build目录validation_audit.json，含源码/工具/串口/统计哈希。

板测：COM12，115200/8N1，Digilent JTAG 3MHz，10次重新配置启动（不是10次断电）全部通过；19次b、10次p、2次k、2次e、3次s、完整w和A/U/Z均通过。FIR/STREAM/调度/A/B误差0；故障注入两次均0→5077→0。logs/board_p02_final_validation_v2下serial_raw.txt、results.json、summary.json及下载日志完整保存，串口/硬件管理器已释放。

| 窗口 | 最小 / 中位 / 最大CPU周期 | 解释 |
|---|---|---|
| CPU调度4×504 | 3606 / 3615 / 3623 | 中位51.444μs |
| 硬件调度4×504 | 540 / 540 / 543 | 中位7.685μs，约262.34MSa/s；配对加速中位6.689倍 |
| DMA LONG 8192B | 484 / 485 / 488 | 软件配置+复制+轮询，约1187MB/s |
| FIR RETRIGGER 504×100 | 19019 / 19020 / 19028 | 约186MSa/s，含CPU启动/轮询 |
| N=256软件E2E | 53803 / 53828.5 / 53843 | 约334.2kSa/s，含打包/DMA/检查，UART在外 |

k两次均DMA c=528、rb=wb=8192、rw=2、ww=0、bst=2；约2016.97MB/s。FIR c=73/run=72、in=out=64、iw=ob=0、bl=256。A/B排除初始CSR配置、输入生成、输出毒化、校验和UART；CPU路径运行中每块配置/轮询计入。该2016点窗口不能替代评分用同N=256系统总延迟，FIR计数与旧76周期边界仍需P00c统一。

相对L040：LUT减少318（约2.40%），FF增加377（约4.44%），BRAM/DSP不变；HW中位539→540周期（约+0.19%），DMA LONG485不变。其他微小周期变化不作为新增性能收益；本轮主要收益是复位可靠性与RAM控制告警消除。相对串行硬件775→540周期的历史受控优化收益仍为用时−30.32%、吞吐+43.52%。

失败/中断记录：第一次自动板测目录board_p02_final_validation在Vivado冷启动等待期间UART先超时，脚本在正式编程循环前检测failed并停止，没有下载新位流。加入programmer_ready握手、初始化最长600s/单次下载120s、双向失败标志后，在独立_v2目录完成全部验收。这是脚本启动同步问题，非板上功能失败。此前domains与commit两次主动停止的中间构建仍标NOT_RELEASED，不进入交付。

交接下一步：先P00c统一核吞吐及N=256系统延迟，再根据关键路径/资源报告选择P09或P10/P11中的一个机会项；当前P03历史overlap +0.118ns完成记录保留，新增P03b记录当前+0.1ns机会目标未完成。23日性能可靠性冻结，24日音频，25–26日材料。当前P02关闭不覆盖未来音频域、独立时钟停止或独立单端复位，新接入必须重新审查。

### L045｜P00c核级计时对齐（2026-11-19）

仅改tb_fir_wrap_quad和tb_fir128_dma，加入独立边沿记分板；未改RTL、固件或位流，正式版本仍L044。发现旧76周期是CTRL总线任务调用前至o_done观察的窗口，CONT实际引擎接受至末输出72周期；当前128位末输出后1周期RAM提交/DONE，接受至DONE73周期。独立干净系数块c=73、run=72是清历史额外1周期，含义与CONT总完成73不同。详见[P00c性能计时边界](P00c性能计时边界.md)。不是新增算术性能收益。

首轮fir_p00c_edges两例通过；补DONE边界断言后最终fir_p00c_edges_final覆盖fir128_dma、fir128_sched、wrap_quad三例。编译初次因测试台clk声明晚于monitor使用被拒绝，已调整声明顺序后重新编译，未触及硬件。新增N256独立块/CONT零输出校验、既有非零数学参考、计数冻结及每次DONE边界对比保留。原日志不覆盖。

P00c仍部分完成：下一步完整N256系统链路、软件提交窗口和板测；当前3.37/3.556/3.507均对应不同窗口，不能混写排名成绩或宣称提升。当前已上板成绩、资源及哈希不变。

### L046｜P00c完整N256链路基准及真实CPU仿真（2026-11-19）

新增fir_latency.c、build_firmware -LatencyTest独立模式及tb_soc_perf的latency128。首块脏系数、第二块干净系数，预配置DMA LONG/512B，正式输入和golden，打包/配置/校验/UART均在CPU窗口外；运行中FIR启动/轮询计入，超时/错误中止，误差必须0。仿真3312B、UART版本3352B，两者编译通过；正常9160B固件重编译SHA仍81305a...b00f，与L044逐字节一致。P01头文件注释修正为stream组数及末out_fire边界，不改寄存器或RTL。

perf_p00c_latency完整CPU仿真PASS：两次最大误差0、CPU窗口各504周期≈7.172μs；首搬入AR→末搬出B601/604数据周期≈4.623/4.646μs。首次FIR接受→末输出117、第二次73周期，最后提交额外1周期。第二次核节省44周期但轮询相位使总窗口未降，不能宣称对应系统加速。阶段事件与解释见P00c性能计时边界，原始日志与latency_summary.json在该回归目录。首次编译因lrun声明顺序失败，调整测试台后重编译通过；Windows临时obj锁文件按现有脚本验证实际xsim快照，最终退出0。

仅测试台/固件/构建入口变更；板上仍L044，未称新增板测。P00c核计时和完整链路仿真完成，板测仍待办，整项不勾选。下一步制作经源指纹/INIT核对的独立固件候选，重复板测后恢复正常镜像；不复用硬编码旧native504的补丁脚本。硬件资源/时序成绩不变。

### L047｜P00c 独立延迟测试位流候选（2026-11-19）

**结论：已产出独立测试候选（固件 + 位流 + 审计证据），但尚未上板，P00c 不勾选。** 正式交付版本仍 L044，`logs/board128_build_p02_margin/soc_board128.bit` 与 9160B 正常固件未动（复核 SHA-256 仍为 `f5c67d75…618d`，与 L044 一致）。

目标与起点基线：为 P00c 系统延迟板测准备独立固件镜像的候选位流，硬件配置/时钟/约束与 L044 保持一致。

改动文件与实际行为：本次**未修改 RTL、时钟、约束、构建脚本、测试台或计划表**。新增内容均在 `logs/` 下：固件候选 `logs/firmware_latency_uart_candidate/`；候选实现 `logs/board128_build_p00c_latency/` 与裕量候选 `logs/board128_build_p00c_latency_margin/`；审计工作目录 `logs/p00c_lat_work/`（`audit.tcl`、`verify_bram_init.py`、`make_manifest.ps1`、三份 console 日志）；FIFO 载荷审计 `logs/p00c_lat_margin_payload/`。

设计决定 / 寄存器和语义变化：无。未改固件功能（`-LatencyTest` 独立模式本身是 L046 已入内容），未改硬件语义。

运行命令、RunTag、编译参数：
- 固件：`./tools/build_firmware.ps1 -OutDir logs/firmware_latency_uart_candidate -LatencyTest`（不加 `-SimPrintOnly`）。
- 候选：`vivado -mode batch -nojournal -nolog -source tools/build_board_wide.tcl -tclargs 128 bit p00c_latency logs/firmware_latency_uart_candidate/fw128.mem 4 1`（工作目录 `logs/p00c_lat_work`）。第 6 参 `1` = `P_SCHED_EN=1`，与 L044 交付配置一致。
- 裕量：`tools/improve_board_margin.tcl logs/board128_build_p00c_latency/impl.dcp logs/board128_build_p00c_latency_margin`（L044 同流程；优化期间临时 0.100ns 内部 setup 不确定度，签核前恢复 0.000ns）。
- 结构/Gray：构建内置 `check_bram_reset` 与 `check_gray_report`，裕量流程重跑一次。
- 载荷：`tools/audit_fifo_payload.tcl logs/board128_build_p00c_latency_margin/impl.dcp logs/p00c_lat_margin_payload`（只读，不写回 DCP/bit）。
- 审计：`logs/p00c_lat_work/audit.tcl`（`report_timing`/`report_drc`/`report_cdc -details`/`check_timing`/16 bank INIT 转储）。

验证范围、原始日志、失败/中断及未验证项：
- 固件候选与 L046 的 `logs/firmware_latency_uart` **逐字节一致**：3352 B，`latency_test_only=true`、`sim_print_only=false`、`print_base=8192`、`cpu_hz=70270270`，SHA-256 `c7d4312e885173b6b0c3675fa5e600aacab1563021f7ec04003ed25f536f573f`；`fw128.mem` 210 行，SHA-256 `2bfc71905217c39a6488cd19118b62921840c393e7500f1d21033c1663bf28f2`。
- 第一轮误用 `P_SCHED_EN=0`（12101 LUT）被拒：与交付硬件不同构，且布线后 WNS −0.082 / TNS −0.991 / 27 失败端点（不出位流）。目录 `logs/board128_build_p00c_lat/` 保留并标 `NOT_RELEASED.txt`。
- 候选基础实现：布线后 WNS **0.000** / TNS 0 / 失败端点 0；裕量后 **WNS +0.045 / WHS +0.036 / WPWS 2.716**，setup/hold/pulse-width 均 0 失败；CPU 组 +0.324，数据域 +0.045。
- 未验证（必须列明，不得写作“全部通过”）：候选位流**未上板**（本轮不下载 FPGA、不占用 COM12），延迟固件未在任何硬件上运行；`report_cdc` 只做到汇总与 `-details` 报告归档，**未生成 L044 那样的逐行分类文件**（`cdc_classification.json`），因此“CDC 分类完成”不成立；P00c 的板测重复采集、正常镜像恢复均待办。

板上原始串口 / 测量窗口 / CPU与数据域实际频率：本轮无上板数据；时钟不变（`clkout0` 70.270MHz、`clkout1` 130.000MHz）。

资源、setup/hold、DRC/CDC 与功耗证据：
- 资源与 L044 完全一致：12924 LUT（11392 logic / 1532 LUTRAM）、8876 FF、18 RAMB36、167 DSP。
- BRAM 异步控制来源：`check_bram_reset` 覆盖 18 个 RAMB36 的 ADDR/EN/WE，`bram_reset_sources.tsv` 只有表头，unexpected=0。
- Gray 总线：10 组 / 44 位全部 MET，无 VIOLATED；最小 slack 4.863ns（限制 6.153ns），最大实际 skew 1.290ns，与 L044 一致。
- FIFO 载荷：5 通道全部通过；预算 CPU→数据域 12.307ns、反向 22.769ns，最小 slack 5.605ns（u_ar），最大载荷 delay 6.735ns。
- DRC：独立 `report_drc` 0 Errors、19 Warning violations（CFGBVS-1×1、DPIP-1×6、DPOP-1×7、DPOP-2×3、PLBUFGOPT-1×1、PLCK-23×1）、120 Advisories（REQP-31）；REQP-1839 为 0。`write_bitstream` 报 18 warnings（与独立报告计数差 1，与 L044 同现象）。`check_timing`：no_clock 0、unconstrained_internal_endpoints 0、loops 0。
- CDC 汇总：`clkout1→clkout0` 67 端点（61 safe / 0 unsafe / 6 unknown），`clkout0→clkout1` 2112 端点（1840 safe / 206 unsafe / 66 unknown）；因整域异步分组，这些 crossing 呈 `User Ignored`，安全性仍靠 FIFO 指针协议，未据此声称 CDC 洁净。
- SRAM 初值：从最终网表 16 个 bank 的 `INIT_00..7F` 重建 65536 B，与 `fw.bin` **逐字节 0 差异**（`firmware_init_check.json`：`mismatched_bytes=0`）。
- 功耗：未测。

固件/bit/DCP 路径及 SHA-256：
- 候选位流 `logs/board128_build_p00c_latency_margin/soc_board128.bit`，3825900 B，SHA-256 `109629ff0f765028eb3016636c25c3724dec0458879d16bdf67e16b940d5c138`；对应 `impl.dcp` 与 `source_manifest.json`（28 个硬件输入 + 4 个构建输入指纹）同目录。
- 固件 `logs/firmware_latency_uart_candidate/fw.bin`，3352 B，SHA-256 `c7d4312e885173b6b0c3675fa5e600aacab1563021f7ec04003ed25f536f573f`。
- 交付基线未覆盖：`logs/board128_build_p02_margin/*` 与 `logs/firmware_ab_release_v2/fw.bin` 保持原样。

对比结果、能否替换当前基线、回退路径：**不能替换交付基线**，这是独立测试候选（延迟固件专用）。回退即回到 L044 位流与 9160B 正常固件；两者均未被本次改动触达。

下一步；计划表哪些项可以勾选：无勾选项（P00c 仍未完成）。下一步为：先按需要补 `report_cdc -details` 的逐行分类，再在用户许可时上板重复采集（含正常镜像恢复），最后才讨论 P00c 勾选；不上板前不得把本候选当作板测结果。

### L048｜P00c候选复核、重复上板及正常镜像恢复（2026-11-19）

L047候选全部28硬件输入+4构建输入指纹与当前文件匹配，bit/fw哈希一致；复跑verify_bram_init，从16 bank重建65536B与3352B固件补零逐字节一致。CDC新旧报告提取2145行逐行完全一致，引用L044协议/物理审查补cdc_classification.json（2128载荷、15指针、2 IRQ，无未分类）；不声称报告零Critical。静态资源/时序仍12924/8876/18/167，WNS/WHS +0.045/+0.036ns。

COM12、115200/8N1、Digilent3MHz，10次重新配置启动，每次运行两次N256，共20次，最大误差均0。首块系数加载CPU周期507/508.5/512（min/median/max，7.236μs）；干净系数独立块506/508/513（7.229μs）。原始首块[510,508,508,507,512,511,511,507,508,509]、第二块[508,507,508,513,508,508,509,512,506,508]。窗口排除打包/预配置/校验/UART，运行中的控制/轮询与计时读开销计入。不是上电延迟，也不是数据域AR→B硬件计数。

第11次重新配置恢复L044正常位流并确认启动FIR/STREAM/SCHED及p/k/b/e/w/AUZ全PASS，p LONG485、RETRIGGER19028、E2E53830，A/B3616/540，err=0；故障注入0→5077→0。下载脚本与capture均退出0，JTAG/串口已释放。正常bit仍f5c67d75...618d，未覆盖；候选109629ff...c138仅作专用测速镜像，正式交付仍L044。

原始日志/统计/脚本在logs/board_p00c_latency_validation，候选validation_audit.json补齐审计与板测信息。P00c可以按已记录窗口勾选，仿真AR→B不冒充板测；不将7.23μs与初赛不同窗口5.9μs直接算收益。硬件没有新增计时计数器。回查发现L046仿真默认P_SCHED_EN=0、候选为1：补tb_soc_perf仅latency模式启用scheduler，另存perf_p00c_latency_sched1复核，不影响既有perf64/128配置。

配置一致性复核已完成：perf_p00c_latency_sched1真实CPU仿真PASS，两次误差0，CPU均504周期，AR→B仍601/604周期，与旧仿真一致。仅latency模式使能调度器，原perf64/128保持关闭。

后续：P09/P10/P11按关键路径择一评估，不牺牲四路吞吐；23日冻结，24日音频安排保持。

### L049｜P09 CPU提频候选启动（2026-11-19，进行中）

L044最终DCP只读CPU时序检查：17级逻辑、13.526ns延迟，82.6%为布线；现有70.270270MHz CPU裕量+0.324ns。VCO1300MHz不变，除数18.125→71.724138MHz/+0.035ns，18→72.222222MHz/−0.061ns，17.5→74.285714MHz/−0.445ns；hold均+0.036ns。只读评估未写DCP/bit。

选择72.222222MHz候选，先完整重新实现，未通过不交付。新增板级/两种时钟源参数P_CPU_DIVIDE，0保持各自原默认；build_board_wide第9参数支持CPU除数并验证固件build.json cpu_hz，非法步进和不匹配固件的负向拒绝测试通过。四路FIR、130MHz数据域、UART分频和指定CPU核不改。候选固件9168B、CpuHz72222222；独立实现board128_build_p09_cpu72已启动，源指纹冻结在该目录source_manifest.json。

默认/72MHz真实MMCM模型复位和频率检查在system_p09_clocks两例全部通过，周期分别14.231/13.846ns，数据周期均7.692ns；按钮保持/短脉冲/重复复位恢复通过。72.222MHz真实CPU latency128_cpu72仿真ALL PASS，两次误差0，CPU518/517周期，首AR→末B均602数据周期；仅新时钟比例验证，不是板测或新增系统提速。完整布局/布线、最终审计及板测尚未完成，P09不勾选。板上与正式交付仍L044。工作区新增参数默认保持旧行为，但源码哈希已经变化，不能将新源码指纹等同旧L044原构建；L044所有旧产物保留。评估与复现见[P09CPU提频评估](P09CPU提频评估.md)。

### L050｜P09实现策略对照（2026-11-19，进行中）

原72.222MHz完整综合通过，18银行BRAM结构unexpected=0。ExtraTimingOpt布局策略在Post Placement Timing Optimization等阶段耗时显著高于基线，虽仍消耗CPU但长期无最终结果；主动停止该进程以限定试验成本，保留完整日志与synth.dcp，原目录标NOT_RELEASED。未产生最终STA/位流，不能据此说候选已经时序失败。未改板上L044。

复用相同已综合网表，独立目录board128_build_p09_cpu72_explore改place_design -directive Explore，重新opt/place/phys_opt/route/phys_opt；不是固件补丁，也不是拿旧L044布线冒充新实现。脚本logs/p09_cpu72_work/explore.tcl，日志explore_console.log，源指纹及parent_synth SHA另存。完成后仍需最终签核、位流/INIT/CDC/FIFO审计和板测。P09继续不勾选。

### L051｜P10实际位宽舍入电路独立探针（2026-11-19，未集成）

等待P09物理实现期间，只在logs/p10_round_probe建立48位输入/16位输出/shift15候选，主线src/fir未修改。数学可行性181690例通过；旧RTL与候选对比337707例全部一致（极值、量化区间内半LSB/饱和边界及随机）。候选按有符号floor商、guard/sticky/奇偶进位、34位保留正向溢出后饱和，避免旧全宽绝对值和恢复符号。

四路独立输入OOC综合，旧656 LUT→候选76 LUT，FF/DSP均0，模块节省580 LUT（88.4%）；不等于整机可直接减580，未做全参数RTL、SoC集成/完整实现或板测。所有脚本/报告/哈希在该目录summary.json。P10继续不勾选，保留为P09之后有实测依据的面积候选。P09当前仍Explore实现中，未改板上L044。

### L052｜P09 71.724MHz局部时钟候选签核与接板待办（2026-11-19）

72.222MHz的Explore完整新实现仍在收尾，暂未通过。为保留可交付的保守档，另建立board128_build_p09_cpu71_eco：从L044最终已布线DCP局部修改MMCM CLKOUT0_DIVIDE_F=18.125，并替换16个SRAM bank全部INIT为匹配71724138Hz的9168B正常固件，然后重新route_design并签核。**这不是新的全量RTL综合/布局，必须明确标为局部clock/INIT ECO。** 指定CPU核、总线状态机、FIR数学路径不改。

源差异审计：相对L044记录，只有两种时钟源和板顶三份RTL的可选CPU分频参数传递改变；逆向去除这些改动后，三份文件SHA与L044逐字节匹配，其余硬件源SHA原样。网表审计以“只调整期望MMCM参数、屏蔽SRAM INIT的父网表”为golden，路由后的实际网表同样屏蔽INIT后规范化逐token完全一致，sha b72916baf5e2c55b6c4a6f938f34e90328fdf7beafd27c30062bb2038bad4675。未把额外硬件改动伪装成固件更新。

最终WNS/WHS/WPWS +0.035/+0.036/+2.716ns，setup/hold/PW失败均0，12924 LUT/8876 FF/18 RAMB36/167 DSP；内部+0.1ns目标仍未达到。MMCM实际属性20ns输入、M52/D2、CPU除18.125、数据除10，名义71.724138/130MHz。Gray10组满足；18个BRAM ADDR/EN/WE异步来源0；CDC2145行与L044逐行一致、分类文件补齐。FIFO5通道实际预算通过：正向12.307ns、反向因新CPU周期收紧为22.307ns，最小slack5.605ns，最大payload delay6.735ns。审计中仍出现与L044一致的29条RAM宏WCLK非叶起点警告，报告中的实际payload起点均为内部叶CLK，没有借此称工具零告警。

16 bank重建65536B，9168B固件补零逐字节无差异。候选位流logs/board128_build_p09_cpu71_eco/soc_board128.bit，SHA cd493933d9f374a2bffe151ba2759d53fdd44435b01c832f83f35a42d25ce1b5。固件logs/firmware_p09_cpu71/fw.bin；源指纹、父DCP SHA、ECO脚本在候选source_manifest.json，实际脚本及检查在logs/p09_cpu71_work。DRC最终0 errors，遗留告警如L044，未豁免时序或RAM控制问题。

上板前首次启动capture失败：COM12 FileNotFound，重新枚举只剩蓝牙口，CP210x已断开；未启动下载，未编程任何新候选。失败原始目录logs/board_p09_cpu71_validation保留，后续重试须新目录/清晰标记以免误读旧failed文件。已请求用户接板，P09继续不勾选、正式版本仍L044。等待期间生成同71.724MHz的独立N256延迟固件变体，以便新频率板测后统一评分窗口，再恢复正常演示镜像；变体尚在生成，不称通过。

### L053｜71.724MHz两种候选准备完成，等待接板（2026-11-19）

正常演示候选静态验收完成：board128_build_p09_cpu71_eco/soc_board128.bit，SHA cd493933d9f374a2bffe151ba2759d53fdd44435b01c832f83f35a42d25ce1b5，9168B正常固件。独立N256候选board128_build_p09_cpu71_latency/soc_board128.bit，SHA f13f2d94ceba423d8185617297fa7ab44e86909f88125a9e54133791309a2dae，3352B延迟固件firmware_latency_cpu71_uart（与既有延迟UART代码字节一致，仅运行时钟点变化）。两者CPU均71.724138MHz、数据130MHz；时序+0.035/+0.036/+2.716ns、失败0，资源仍12924/8876/18/167。

延迟候选只替换已签核CPU71网表的INIT，规范化后门级逻辑/时钟逐token相同；16 bank全部65536B重建匹配3352B固件补零。正常候选的source_delta_proof、logic_check、最终报告/Gray/CDC/载荷审计保留；两候选分别validation_audit.json、source_manifest.json，末次逐文件指纹均匹配。正常候选CDC2145行与L044一致；反向FIFO预算按CPU新周期收紧为22.307ns并通过，未将旧22.769ns预算套用新频率。

COM12首次capture失败发生在下载脚本启动前；复查只剩蓝牙虚拟口，没有任何CP210x/USB串口，用户接板问题已发但尚未获回复。**本轮未下载任何新位流，没有新板测成绩，P09继续不勾选。**正式交付保持L044，不将名义+2.07%写作已上板收益。失败目录board_p09_cpu71_validation保留；已准备干净重试脚本目录board_p09_cpu71_validation_v2（尚未运行），含capture.py/program.tcl/summarize.py，统计已改按71724138Hz换算，与L044比较微秒而非跨频率直接比较周期。

接板后顺序：先启动_v2/capture.py，再运行_v2/program.tcl；正常候选10次重新配置、19次b、10次p及k/e/s/w/AUZ。随后用同CPU71独立延迟候选重复10次配置/20个N256块，校验误差0；最后恢复并复检CPU71正常候选。任一失败恢复L044，静态候选不能提前替换正式版本。P00c旧7.236/7.229μs成绩属于70.270MHz L044，新频率必须重测后更新，不套用。

72.222MHz Explore完整实现仍在post-route优化，不作为当前可交付点；结果以后续impl_timing.rpt/final_status.json为准，不能把中间负slack当作最终测量。P10独立探针成果见L051，仍未集成。后续优先完成CPU71上板取舍，再集成有证据的舍入面积优化。

### L054｜P09 71.724MHz正式验收、延迟复测与正常镜像恢复（2026-11-19）

**结论：P09按71.724138MHz已验收档位完成，正式正常位流已切换并恢复到该版本。** CPU名义频率相对70.270270MHz提高2.068966%，数据130MHz、四路FIR、DSP/BRAM/LUT/FF不变。局部clock/INIT ECO方法和严格源/网表差异证明见L052，不将其写成新的全量综合/布局。内部0.1ns裕量未达，不作虚假勾选。

用户确认重接后CP210x恢复COM12，Digilent210251A08870、3MHz下载正常。board_p09_cpu71_validation_v2完成10次JTAG重新配置启动（非断电）、19次b、10次p、2次k、2次e、3次s、完整w和A/U/Z，全PASS，FIR/STREAM/调度/A/B误差0、故障0→5077→0。所有p都确认PERF cpu_hz=71724138。原失败目录未复用。

| 窗口 | 最小 / 中位 / 最大CPU周期 | 按71.724138MHz换算 |
|---|---|---|
| CPU调度4×504 | 3678 / 3678 / 3684 | 中位51.280μs |
| 硬件调度4×504 | 550 / 551 / 552 | 中位7.682μs，约262.42MSa/s |
| DMA LONG 8192B | 493 / 494 / 497 | 中位约1189.40MB/s |
| FIR RETRIGGER504×100 | 19226 / 19229 / 19234 | 中位约187.99MSa/s |
| N256打包/DMA/检查E2E | 54969 / 54979 / 54979 | 中位约333.97kSa/s |

同次配对A/B加速比中位6.686倍；这是配对比值的中位数，不是两个独立周期中位数直接相除。k两次均DMA c528/rb=wb8192/rw2/ww0/bst2、FIR c73/run72/in=out64/iw=ob0/bl256。数据域纯DMA带宽仍2016.97MB/s。

相对L044应比较微秒，不能直接比较不同频率的CPU周期：CPU调度用时−0.320%，硬件调度−0.031%，DMA软件LONG−0.209%，FIR重触发−0.950%，含检查E2E+0.067%。主要确定收益是CPU主频+2.07%；其余微小变化不夸大为新的DMA/核吞吐提升，FIR重触发测得约0.96%吞吐增加。没有未知队伍数据，不预测排名分数。

随后board_p09_cpu71_latency_validation用同71.724MHz独立延迟位流重复10次配置/20个N256块，均最大误差0。首次系数加载[518,524,518,516,518,516,524,516,516,518]，min/median/max516/518/524；干净系数10次均518周期。两种CPU窗口中位均7.222115μs，较L044首次/干净7.236346/7.229231μs变化−0.197%/−0.098%，仅小幅变化，不宣称同主频同比改善。窗口仍排除打包/预配置/校验/UART，运行中启动/轮询计入；不冒充数据域AR→B硬件计数。

最后第11次配置恢复71.724MHz正常候选，并通过启动及p/k/b/e/w/AUZ完整复检，PERF cpu_hz71724138。两个capture与program均退出0，COM12/JTAG已释放。正常板测及延迟板测目录的serial_raw.txt/results.json/summary.json/program_console.log完整保存，候选validation_audit.json含日志哈希和恢复证据。

当前正常bit：logs/board128_build_p09_cpu71_eco/soc_board128.bit，SHA cd493933d9f374a2bffe151ba2759d53fdd44435b01c832f83f35a42d25ce1b5；9168B正常FW：firmware_p09_cpu71/fw.bin，SHA a19783b66463071b605c4f694710c7913b8a7d3559f5e14150ac13ca17949c5f。独立延迟bit f13f2d94ceba423d8185617297fa7ab44e86909f88125a9e54133791309a2dae，仅测速用；3352B FW仍c7d4312e885173b6b0c3675fa5e600aacab1563021f7ec04003ed25f536f573f。当前正常资源12924/8876/18/167，WNS/WHS/WPWS +0.035/+0.036/+2.716ns、失败0。回退保持L044 f5c67d75...618d及9160B旧正常FW，不覆盖。

72.222MHz探索结论：原ExtraTimingOpt主动中断记录保留；Explore相同新综合DCP完整实现完成，最终WNS−0.110/WHS+0.056/WPWS+2.716ns，36个setup失败、hold/PW失败0，12903 LUT/8772 FF/18 BRAM/167 DSP。最差路径在130MHz数据域DMA e_rb→rnext_b同步复位控制，不能据此说CPU核心本身最高只能71.724MHz。标NOT_RELEASED，不生成/下载该候选位流。原始logs/p09_cpu72_work/final_status.json、explore_console.log及该build报告留档；观察进程已结束，无遗留后台构建。

下一步：P10按L051探针做参数兼容、逐位RTL等价、FIR/系统回归、完整实现/资源和上板A/B后再决定合入。未改主线rounder，仍不勾选P10；音频集成与24日实测排期不变。所有最终发布材料按CPU71新窗口更新，历史L044/L048数据不删除。收尾发现计划表出现旧Nov17状态，备份logs/p09_cpu71_work/plan_before_final_sync.md，按HEAD排期框架与L054证据恢复已完成项和23/24日安排；未改RTL/成绩，仅修正文档状态。

### L055｜P10参数化等价舍入改写与验证启动（2026-11-19）

已在fixed_round_shift_saturate改0<SHIFT<IN且OUT<=IN分支为有符号floor商+guard/sticky/奇偶进位+饱和，额外1位避免正向进位溢出；SHIFT1专门避免空切片。原SHIFT0、全位移和宽输出legacy分支保留，不改寄存器/流水/四路/指定CPU核。旧模块保存src/sim/model/fixed_round_shift_saturate_legacy.v为测试参考，另备份logs/p10_source_before。

纯算术和整合测试均421929组PASS：375组小位宽/输出/shift配置穷举、实际48/16/Q15的337707组边界/随机、宽输出旧X行为兼容；有效参数以有符号除法/精确余数独立数学参考对照。日志p10_equivalence和fir_p10_integrated/round_equivalence。编译后仅清理空行尾空格，before文件与source_cleanup.json证实tokens完全一致，不改行为。FIR12例与CPU71 latency真实CPU仿真仍在运行，未宣称整体ALL PASS。

build_board_wide可选第10参placement策略，默认保持ExtraTimingOpt，新候选将显式Explore；固件沿用匹配71724138Hz的9168B正常FW。后续全新综合/布局布线，禁止拿旧L054 DCP仅改INIT替代新rounder；当前板上仍L054。P10不勾选，实际整机资源/时序和板测待验收。详见[P10舍入电路优化记录](P10舍入电路优化记录.md)。

### L056｜P10集成回归通过、全新实现启动（2026-11-19，进行中）

fir_p10_integrated完整12项全部PASS（含参数等价、32/64/128位wrapper/DMA/调度/CONT/背压/复位与P01边界）；perf_p10_integrated的CPU71.724MHz真实CPU链路PASS，两次正式N256误差0，CPU515/511周期，数据域首AR→末B603/599周期。没有同频旧RTL对照前不把这些数值当作性能提升；已用冻结legacy模块替代rounder另启动p10_legacy_control同固件/同频/同测试台对照，主线硬件不变。对照已完成ALL PASS：旧/新两次CPU515/511周期、所有链路事件和最终1629757061ps结束时刻完全相同，误差0；comparison.json在logs/p10_legacy_control。证明本改动不增加该窗口的RTL周期，不把它写成性能提升。

全新RTL综合/实现board128_build_p10_round71已启动（非ECO补丁），目标CPU71.724138MHz、数据130MHz、四路保持，正常固件仍9168B/a19783...c5f；独立工作目录logs/p10_round71_work。完整命令：build_board_wide.tcl -tclargs 128 impl p10_round71 logs/firmware_p09_cpu71/fw128.mem 4 1 default none 18.125 Explore。source_manifest在候选目录，冻结当前硬件/构建输入指纹。

实际整机资源/最终STA/Gray/CDC/INIT及板测尚待完成，P10继续不勾选，当前交付/板上仍L054。独立656→76LUT不套用整机。后续若签核失败，保留原版并记录原因，不通过放宽频率或约束制造收益。

### L057｜P10综合网表与增量物理策略对照（2026-11-19，进行中）

P10新综合网表12455 LUT/8705 FF/18 RAMB36/167 DSP，BRAM异步ADDR/EN/WE来源0，综合通过；这是综合阶段，不与L054最终12924/8876直接相减报交付收益。主流程进入布局/物理优化，最终STA未知。

另用同一P10新synth.dcp启动incremental实现，参考L054 CPU71 impl.dcp，仅复用未变更逻辑的物理位置/连线，不导入旧rounder功能，不是INIT补丁。新目录board128_build_p10_round71_incremental，脚本logs/p10_round71_work/incremental.tcl，manifest记录新synth SHA、旧物理reference SHA及脚本SHA。CPU/数据时钟和正常固件与主候选相同，两种策略都须最终签核/板测，不提前采用任何候选；P10不勾选。

### L058｜P10布线中断复核与检查点续跑（2026-11-20）

用户继续任务后检查：旧主流程/增量流程日志分别停在11/19 23:09:52/23:09:47的中间布线阶段，无Vivado进程、旧session不可恢复，均没有impl.dcp/最终STA。因此记录为中断，不根据中间负slack判时序失败，也不认为已经通过。两原目录标NOT_RELEASED，原始日志不覆盖；中断具体外因未确定，不编造断电/崩溃原因。

逐一复核原source_manifest全部硬件/构建输入指纹匹配，placed.dcp存在；主/增量分别在board128_build_p10_round71_resume和board128_build_p10_round71_incremental_resume从冻结placed.dcp重跑route/phys_opt，增加routed.dcp检查点以减少再次中断损失。新manifest保存parent_placed SHA和实际续跑脚本SHA；不是重复综合，也不是使用旧rounder网表。工作目录仍p10_round71_work，日志resume_console.log/incremental_resume_console.log。当前板测/交付仍L054，P10继续不勾选。

### L059｜P10主方案最终STA失败与限定收尾（2026-11-20，进行中）

主续跑完成：12233 LUT/8783 FF/18 RAMB36/167 DSP，WNS −0.346ns/TNS −12.041ns、76个setup失败；hold +0.048ns、PW +2.716ns且失败0。最差在130MHz DMA e_wb→wnext_b_r同步控制，13级逻辑，不在新rounder。18 BRAM异步ADDR/EN/WE来源0、Gray检查通过，但不能替代最终STA。主目录board128_build_p10_round71_resume写final_status.json/NOT_RELEASED，冻结最终DCP/报告哈希，未生成或下载位流。相对L054少691LUT/93FF仅为未签核候选统计，不报交付面积或功耗收益。

另启动一次已有improve_board_margin.tcl限定clock_opt/hold_fix收尾，目录board128_build_p10_round71_margin，输入DCP/脚本SHA已保存；临时+0.100ns用户setup uncertainty优化后恢复0，内在jitter保留，CPU71.724138/数据130MHz不变。增量续跑还在post-route，均待最终结果。额外read-only模块边界review仅检查L054层次，不替换网表或生成位流；工具help输出方式两次失败保留日志，后续改普通help，不影响构建候选。

正式板上/交付仍L054，P10未验收。通过资源减少不能覆盖时序违例；收尾无可签核候选则保留稳定镜像并记录取舍，不无限扫策略。

### L060｜P10机会项本轮暂不采用，保留L054（2026-11-20）

增量方案最终12434 LUT/8877 FF/18 RAMB36/167 DSP，WNS −0.547ns、291个setup失败，hold +0.036/PW +2.716ns且失败0；最差DMA e_size→wnext_b_r控制。主方案一次限定clock_opt/hold_fix恢复原用户uncertainty后仍−0.346ns/76setup失败，脚本按门禁退出1，没有写新DCP/bit。各目录final_status.json/NOT_RELEASED及报告指纹已归档。两种完整实现均未达到130MHz数据域时序，不能为LUT减少而降频或带违例上板；不再盲扫策略，P10本轮暂不采用。

当前板上/交付仍L054正常cd493933...ce1b5，本轮没有JTAG下载或新板测成绩。现有38个P10冻结输入指纹均匹配，L054原bit完整SHA仍匹配。候选RTL/逐位与系统对照保留，P10继续不勾选；工作区候选并非L054原版全量RTL重建，L054仍按L052–L054已验证ECO复现边界交接。纯read-only模块边界查询未匹配对象，不据此进行网表替换。

后续转向P13估算准备与22–23日冻结证据。已启动L044/L054两已验收DCP的只读vectorless敏感性估算，统一温度/电压/翻转率假设、保留各自实际时钟；不是同负载SAIF或板级实测，不据此给出能量/样本成绩。P13尚未完成。

### L061｜P13只读人工活动敏感性估算（2026-11-20）

新增tools/report_power_vectorless.tcl，本机help核实语法；读取已签核L044/L054的routed DCP，不改DCP/bit或板上镜像。统一typical、固定结温25°C、显式主要供电和6.25/12.5/25%人工活动，UART空闲、复位释放、保留各自真实CPU70.270/71.724与数据130MHz。report_power后保存对应条件；初版同时指定ambient且条件先输出，保留旧目录，最终引用p13_power_L044_v2/L054_v2。

12.5%下L044总/动态0.786/0.688W、L0540.787/0.689W，静态均0.098W，基本持平。完整三档、原DCP/脚本/报告SHA保存在logs/p13_power_work/summary.json与各source_manifest.json。无SAIF、不是实际FIR同负载、不是板级功耗；工具High仅反映人工输入覆盖，不意味着测量精确。默认散热模型非实物，固定结温时环境温度由模型反算。

详见[P13功耗估算与证据边界](P13功耗估算与证据边界.md)，已写后续同负载活动/映射覆盖/板级测点/能量窗口方法。P13仍不勾选，不把0.787W与不同窗口峰值吞吐相除当已验收能量。没有新板测或省电结论，交付仍L054。

### L062｜P10候选隔离与默认硬件恢复（出差期间离线收尾）

P10最终时序未过，已把src/fir/fixed_round_shift_saturate.v从logs/p10_source_before逐字节恢复；新算法保存为src/sim/model/fixed_round_shift_saturate_p10_candidate.v，显式重命名仅供等价测试。tb_round_equivalence改为测试candidate与冻结legacy，421929组（实际48位337707组）仍全部PASS，日志fir_offline_candidate_isolation。原候选未改名的完整字节保存在logs/p10_source_candidate，SHA对应历史P10构建指纹；历史manifest不覆盖，重放P10不得误用已回退的生产路径。

L054 source_manifest中37个硬件.v/.xdc当前全部匹配，证明默认硬件不再带P10候选；新增audio/test文件尚未接入主线、工具修改不在该对照范围，L054仍为已记载ECO流程。原bit/FW不改，无下载/新板测。恢复指纹见logs/audio_offline_work/rounder_restore.json及L054_source_restore_check.json，P10总项继续不勾选。

### L063｜音频四路连接与串行链路离线验证、产物核查（出差期间）

新增audio_quad_stream：单声道16位按时间组四路FIR64位输入，逐样本展开；每组首样本锁存旁路模式，旁路仍过FIR以保持连续历史。最多一组在途，要求FIR独占与共同同步复位，启用前配置系数，不提供任意有限尾包补齐、CPU/DMA仲裁或模拟无爆音保证。未接入SoC，没有增加评分主线FIR资源。

tb_audio_quad_stream使用真实82-tap四路核与独立全卷积/有符号除法ties-even/饱和参考，640点PASS，覆盖随机流控、旁路历史、组内模式请求改变、四个状态复位恢复。tb_audio_end_to_end在48kHz/3.072MHz BCLK运行完整ADC串行→双时钟FIFO→组包→真实FIR→解包→双时钟FIFO→双声道DAC链路；比赛系数/golden向量两轮256有效DAC点、16368位PASS，输入/输出队列另132点/轮检查。第二轮在帧间停BCLK，停钟期间共同复位拉低/释放后恢复时钟，未残留旧数据。每轮4次预期启动欠载，之后无新增欠载，采集溢出0；仿真帧延迟n→n+4约83.33μs，不替代L054系统延迟成绩。

最终audio_offline_audio_release_rtl全部3例通过，使用已恢复默认rounder；开发版offline_serial_v1用当时P10等价rounder，保留但不冒充最终源。OOC单独连接层81LUT/133FF/0DSP/0BRAM/0锁存器；HD.CLK_SRC未设置的时钟估算警告保留，仅综合，不称物理时序通过。源、日志、脚本/资源报告SHA和验证范围保存logs/audio_offline_work/summary.json，所有最终回归manifest输入再次逐文件匹配。

新增tools/check_release_artifacts.py只读核对3个已知正常/专用延迟/回退bit+FW的SHA、L054两种镜像的原始最终STA及INIT记录、8份板测日志SHA和37个硬件RTL/XDC，运行PASS，输出logs/release_offline_check/summary.json。不重读FPGA或INIT，不重跑CDC，不产生新板测成绩，也未完成最终打包。

用户21–22日出差，22日原计划实物工作移至23日优先最终复测；24日音频仍需落实时钟/管脚/供电/SoC所有权/CSR/计数快照及物理CDC，再实物验收。12.288MHz有源振荡器状态已询问，待答，未假定到货。详见[音频离线接入验证与上板清单](音频离线接入验证与上板清单.md)。P14总项仍未完成，单独P14a离线接口/连接层范围可勾选，P16冻结总项不勾选。

### L064｜11月23日最终板测通过、正常版恢复与性能镜像冻结（2026-11-23）

用户接板并明确“最多工作到11月24日晚上”。开工后先离线check_release_artifacts PASS，UART COM12与Digilent210251A08870/3MHz、XC7A100T连接成功；全新目录board_final_1123_normal_v1/latency_v1，未复用旧marker、未覆盖旧日志。沿用已验收原bit，不重新提频或替换P10。

正常版10次JTAG重新配置启动、19次b、10次p、2次k、2次e、3次s、完整w/A/U/Z均PASS；所有FIR/STREAM/调度/A-B误差0、故障0→5077→0。CPU/硬件调度中位3678/551周期，硬件连续2016点7.6822115μs/262.4244MSa/s，配对中位6.686倍；DMA软件LONG494周期/1189.401MB/s，数据域c528/8192B、2016.970MB/s。k两次均FIRc73/run72，输入/输出64拍、无背压。重触发中位19227.5周期/188.0066MSa/s，E2E54974周期/334.001kSa/s。主要中位与19日相同，微小变化不称新优化收益。

随后10次独立延迟配置共20个N256块误差0。首次系数周期[524,524,524,518,524,524,516,516,518,518]，min/median/max516/521/524，对应中位7.2639423μs；521是两中间观测值的平均，不是一次实测值。保留系数10次均518周期/7.2221154μs。首次中位较19日+0.579%，范围仍516..524，不能继续写“首次/保留均7.222”。窗口定义仍按P00c，不混用核72/73拍或音频延迟。最后第11次下载恢复正常L054，启动及p/k/b/e/w/A/U/Z复检全部通过，capture/program均退出0，串口和JTAG释放。

冻结包logs/release_final_20261123_v1保存当前正常、专用延迟与L044回退bit/FW、23日原始板测记录、既有静态审计与performance.json、manifest.json，共30文件SHA逐一复核，37个L054硬件RTL/XDC当前匹配。没有复制许可CPU RTL；不等同完整比赛源码提交包。未烧写Flash。正常bit仍cd493933...ce1b5/FW a19783...c5f，资源12924/8876/18/167，既有STA+0.035/+0.036/+2.716ns，同一位流复用原静态签核，未冒充本轮重跑物理实现。旧19日证据保持原样，tools/check_release_artifacts继续PASS。

本轮可勾选P16a性能镜像/证据冻结，不勾选P14音频、P13实测功耗或P16完整材料提交。详见[23日性能冻结与24日截止清单](23日性能冻结与24日截止清单.md)。24日晚停止全部开发，未验收音频不替换正常评分镜像。

### L065｜音频到货确认、V1原理图引脚核对（2026-11-23）

用户确认ADC PCM1808、DAC PCM5102A均已到货；12.288MHz有源振荡器/模块自带晶振状态再次询问待答，不推定有或没有。PDF技能读取本地V1原理图，渲染第1/2页并放大U1L电源、U1D Bank15及JP2，核对JP2针3/4/5/6→H21/H22/K21/J21；H21为IO_L13P_T2_MRCC_15，Bank15接3V3，外部ADC主模式可用于BCLK输入/LRCK输入/ADC数据输入/DAC数据输出。JP2针1=3V3、针2=GND；仍需实物方向/电压确认，不把原理图针号误作照片位置。

新增可选audio_wukong_v1_external_pins.xdc，仅物理绑定/LVCMOS33/输出驱动，不包含时钟、I/O delay或CDC/Gray/载荷约束，默认构建不使用。首probe因XDC中foreach不支持失败，日志保留；改为显式set_property，方向检查留在Tcl，probe_v2通过器件球号/Bank/MRCC核对，未写位流或下载。来源PDF/约束SHA与截图在logs/audio_pin_review_1123，review.json明确未完成音频物理签核。

若无外部晶振，已预计算50MHz输入整数MMCM M29/D2/O59，MCLK约12.2881356MHz、fs约48000.5297Hz（名义+11.03ppm），仅算术备选未实现/签核；ADC须改slave，BCLK/LRCK方向改变，不能混接两个主设备。详见[音频V1引脚与时钟核对](音频V1引脚与时钟核对.md)。新增两个ABITS4 FIFO的Gray预计4组20位，不能沿用AXI10组44位作为完整音频签核。音频SoC接入、时钟/计数/物理审计与实物播放仍待完成，不能勾选P14总项。

### L066｜商家资料复核、选用FPGA主时钟并完成独立验证（2026-11-23）

用户补充商家387（PCM5102A）与480（PCM1808）链接。web入口无法打开，改为直接HTTP下载，原HTML/正文/链接保存logs/audio_seller_1123；480资料ZIP SHA4c781453...c5108，逐成员指纹保存ADC_zip_manifest.json。配套.ino与本地资料字节完全相同，I2S_MODE_MASTER|RX由ESP32提供MCLK/BCLK/LRCK。商家正面图未见晶振，资料未说明模块自带晶振，不据此断言所有实物无晶振。按其支持的slave模式选FPGA提供三路时钟，不再把另购12.288MHz振荡器作为必须前提；外置ADC-master方案保留备选但不可混用方向。

新增src/audio/audio_clock_gen.v，50MHz经整数MMCM M29/D2/O59，VCO725MHz、MCLK12.2881356MHz、BCLK3.07203390MHz、fs48000.5297Hz，名义相对48kHz+11.03ppm（不含板载晶振误差）。ODDR转发MCLK，BUFG分配BCLK，LRCK在BCLK下降沿改变；MMCM不接按钮复位，供下游共同复位期间保持时钟，LOCKED供启动复位控制。PCM1808 MD1/MD0/FMT=0/0/0；DAC SCK按三线PLL接低，格式/静音焊桥按已核对电平。

新增tb_audio_clock_gen、回归audio_clock_gen用例，独立仿真PASS：MCLK周期81.379312ns、帧20833.103250ns、fs48000.530118Hz，验证256:64:1及边沿。OOC综合PASS，7LUT/8FF/1MMCM/3BUFG/1ODDR；初步DRC0Error，仅CFGBVS-1（独立OOC无配置电压设置）Warning，未掩盖。时钟报告、DRC、资源、脚本/源/日志SHA见logs/audio_master_clock_1123/summary.json。未进行布局布线、完整IO/CDC或位流验收，不代表已上板音频。

新增可选audio_wukong_v1_master_pins.xdc：JP2针3/H21=BCLK输出、针4/H22=LRCK输出、针5/K21=ADC数据输入、针6/J21=DAC数据输出、针7/H26=MCLK输出，Bank15 3.3V。默认评分构建不读入，旧external_pins.xdc仅供ADC-master备选。接线/采购文档已明确当前FPGA-master方向，用户无须再为“必须外购晶振”反复确认，但实物供电/焊桥/线路仍需核对。

当前板上仍冻结正常L054，主线37个硬件源指纹继续匹配，check_release_artifacts PASS，未下载任何新音频位流。性能冻结包不修改。下一步音频顶层接入/控制、完整生成时钟与I/O/CDC物理签核，再准备独立候选实物测试；24日晚开发截止不变。

### L067｜独立音频SoC接入、仿真和三轮物理候选（2026-11-23）

新增生成器make_audio_variants.py、独立fir_wrap_audio/soc_top_audio/soc_board_audio、audio_status_snapshot和audio_control.inc；CPU和音频独占同一四路核心，无额外FIR DSP，候选关闭scheduler，不能替代评分版。CSR 0x200页控制/快照，命令a/d/q/x，p/e/w/k先退出；生产FW8856B在firmware_audio_1123_v2，有500ms启动等待。所有权拒绝START/系数写入、退出后CPU重新装载；旁路期间仍维持FIR历史。

所有权和快照audio_ownership_1123_v1 PASS；真实MMCM/ODDR主时钟、I2S和FIR全链路audio_audio_output_fix_1123_v2 PASS（256点/16368串行位，45ns及1ns输入延迟、两次复位）。音频状态改MCLK+采样使能，ADC两级同步，DAC/LRCK改真实BCLK下降沿FF。最初V1 IO setup失败−25.937ns/2，修复后V2 DMA失败−0.586ns/109，V3 DMA失败−0.270ns/45；V3 hold+0.036ns、pulse+2.716ns，14组Gray通过、18BRAM异步控制0，均未生成位流。各轮sources manifest保留，修改前源码归档audio_soc_work_1123/v1_source_before_output_fix、v2_source_before_reset_fix、v3_source_before_cdc_fix。V1物理载荷审计方法原型通过7FIFO+64位快照，非最终签核。

进一步发现原UART边沿检测直接用同步第一级，生成独立uart_audio修正为第二级与其历史比较；音频模式复位改由已同步rst_n_dat释放，ready链使用本地同步复位。L054原UART/37硬件源保持一致；既有P02范围不能扩大声称所有外设CDC均关闭。V4音频CPU控制仿真perf_audio_cdc_fix_1123_v4 PASS（退出后DMA/FIR校验）；V4全链路与完整实现仍运行，完整CPU/UART旧V3源码用例perf_audio_full_uart_1123_v1已通过启动、d/a/q/x，退出后8KB完整p仍运行，不先记总PASS。V4首次调用把Vivado参数放在tclargs后导致usage退出，未构建；重排参数重试开始实际构建，日志保留。

新增三个原创PCM测试音及manifest在audio_demo_assets_1123（1k、12k、混合；48kHz/双声道16bit/5s/淡入淡出）。系数与golden逐项相等，12k数学零点不写成实物近300dB衰减，群延迟约0.844ms不混作评分窗口。具体交接见音频SoC候选收敛与交接.md。

用户上课明确暂停上板；本轮不连接物理UART/JTAG，不下载候选。check_release_artifacts继续PASS，L054和30文件冻结包不变。尚需DMA时序、最终CDC/IO/载荷/INIT完整签核及实物测试，P14总项不勾选。24日晚仍为开发硬截止。

### L068｜音频V4功能与物理组件审计通过，DMA时序仍失败；V5定点改写（2026-11-23）

V4对应audio_audio_cdc_fix_1123_v4两个用例PASS（时钟与完整串行链路256点/16368位），perf_audio_cdc_fix_1123_v4真实CPU控制PASS；audio_uart_cdc_1123_v1收769字节，全部字节覆盖名义及±1.5%波特率、异步相位、收帧中断复位PASS。perf_audio_uart_cdc_1123_v4完整CPU启动N64/128/256与STREAM、真实d/a/q/x串口、稳定后xrun不增长、模式切换不重载系数、退出所有权检查PASS；-AudioCommandsOnly明确排除p，不能宣称此用例验证了性能。旧V3的perf_audio_full_uart_1123_v1仍在完整8KB p中运行，已过BURST1/4，不冒记总PASS。

master130_v4最终setup−0.212ns/23失败，hold+0.036ns、pulse+2.716ns；一次限定布线后clock_opt/hold_fix后仍−0.212ns，未生成位流。资源12610 LUT/8897FF/18RAMB36/167DSP（scheduler关闭，不能同功能对比评分版面积）。最终14组Gray通过、BRAM地址/EN/WE异步源0。新增audit_audio_soc.tcl在20pF短线负载假设下只读审计，DRC Error0，UART第一级真实网表只驱动第二级。原固定M22输入到两个MMCM仍有PLCK-23警告（CLOCK_DEDICATED_ROUTE FALSE）；非零警告保留，不称理想时钟布线。

V4原始2329条CDC由review_audio_cdc.py全部分类，保留71条CDC1/206条CDC13 Critical；这些均在FIFO载荷协议范围，需物理预算与正确性证据，不安装waiver。复位CDC7/11、UART起始检测未知CDC已消除；旧V3报告作负例被拒绝。audio_soc_work_1123/v4_raw_audit与v4_payload_audit完成：7FIFO、64位握手快照预算通过，BCLK C→pin 8.176ns、ADC→sync1 2.805ns；20pF输出、ADC外部45ns、额外2ns guard下，耦合采样余量22.643ns。tools/check_audio_init.py验证16个SRAM字节银行全65536B与8856B生产固件/零填充/128位mem一致；已用已知AB镜像正例及固件、mem、数据INIT篡改负例验证检查器。上述均为组件证据，不能覆盖失败的全局setup。

V4修改前生成器/顶层/构建/时序/捕获脚本保存audio_soc_work_1123/v4_source_before_dma_fix。V5增加独立dma6_audio.v，按拍数计算本页剩余减当前burst，越界边界归整页；避免原byte-add→page-subtract→shift串联。只在地址按4/8/16B对齐、当前burst≤256且不跨4KB的既有AXI约束下等价；362624个边界组合数学恒等验证PASS，实际64/128/128背压DMA回归memory_audio_dma_beats_1123_v5三例PASS，覆盖窄传输、4KB、错误排空及中途复位；perf_audio_dma_beats_1123_v5真实CPU音频控制/退出DMA-FIR自检PASS。V5不增加传输控制周期，没有新带宽板测结论。

V5将20pF假设纳入构建，preflight补充fw128.mem与binary/零填充一致性校验；master130_v5全量实现及perf_audio_uart_dma_1123_v5完整命令仿真启动，仍待结果。L054原37硬件源和评分镜像未修改；用户上课期间继续不连接UART/JTAG。24日晚开发截止不变。

### L069｜补齐音频启用待处理期间的系数写保护（2026-11-23）

审查发现audio_request刚置位而busy_r尚未置位的一拍，背靠背系数AW可能被原busy保护放过。现有普通CPU命令测试因跨域往返较长未触发；不能因此认为所有权完全无竞态。为tb_fir_audio_owner增加精确背靠背控制W→系数AW测试，audio_owner_pending_negative_1123_v5明确失败：resp=0；保留负例日志。修正生成器中系数AW保护为busy_r || audio_request || audio_session，拒绝后返回SLVERR且影子系数不变。owner_pending_fix_1123_v6全部通过，仍包括128点真FIR/旁路历史、快照、部分组STOP和CPU恢复，coeff_ver最终3。

V5生成器/fir_wrap_audio修改前源存audio_soc_work_1123/v5_source_before_owner_guard；V5物理实现与正常UART用例仍运行，但已知缺失该待处理保护，禁止将其作为最终音频候选。V6全量实现master130_v6及真实CPU/UART命令perf_audio_uart_owner_1123_v6、CPU控制perf_audio_owner_1123_v6已启动；DMA拍数算法与V5相同，原64/128/背压回归源仍匹配，无新性能板测。FW仍为8856B生产版，评分L054及其37个硬件输入保持不变。

新增check_audio_signoff.py汇总门禁（需在最终候选实际运行），检查当前源码/同DCP证据、setup/hold/pulse、14Gray、完整INIT、载荷、CDC分类、UART整机、宽DMA、CPU和所有权用例。emit_audio_candidate.tcl只有该门禁通过才允许生成单独离线位流，不接触硬件；拒绝门禁负例测试PASS，未创建输出目录。此处脚本存在/编译通过不代表最终音频签核通过，仍待V6实现结果。用户上课暂停板测，24日晚截止不变。

### L070｜恢复上板、确认评分镜像；音频V6未过时序，V7处理预填充关键路径（2026-11-23）

用户确认板卡已连接，撤销先前上课期间暂停上板限制。17点恢复检测，COM12识别为CP210x，JTAG识别唯一XC7A100T，读探针日志board_resume_1123_v1，无下载。随后check_release_artifacts PASS，已知SHA的L054正常镜像单次重配置，启动、p/k/e/b、3次s、w/A/U/Z及再次k/e全部PASS，保留board_resume_1123_normal_v1原始串口/结果/summary。当前板上恢复正常L054，COM/JTAG已释放。单次复连结果不是重新定义11月23日10轮最终统计。音频模块是否已接线及PCM1808主从配置已另行询问，未获答前不能把FPGA时钟输出接到ADC主模式输出。

V5完整UART命令perf_audio_uart_dma_1123_v5 PASS，但缺待处理系数写保护，且最终setup−0.016ns/2失败；V6修复保护，perf_audio_uart_owner_1123_v6完整命令与perf_audio_owner_1123_v6 CPU控制、owner_pending_fix_1123_v6全部PASS，最终setup−0.223ns/31失败、hold+0.036ns、pulse+2.716ns，一次限定clock_opt后无改善。较早V3源码的perf_audio_full_uart_1123_v1完整8KB p终于全部PASS（四档DMA、504x100重触发和N256 E2E），仅历史整机证据，不替代新RTL签核。V5/V6均无位流。

V6关键路径已移到w_need_r：calc_side后再与prefill串联比较。V7将名义burst先按FIFO门槛上限裁剪，再比较remaining/4KB边界，门槛严格1..63，w_need_r从9位收窄6位；不改AXI突发长度、不加传输状态/周期。tb_dma_audio_prefill直接调用实际新RTL函数，对照未修改的旧calc_side再min(limit)，覆盖10956160组（全4096字节偏移、全部1..63门槛、4档/long、三种beat size、密集短尾及32位随机remaining）PASS，最终目录audio_prefill_equiv_final_1123_v7。64/128/背压DMA三例memory_audio_prefill_1123_v7 PASS，16KB 128位仍1041周期（仿真2046MB/s@130），没有带宽上板提升结论。V7整机CPU/UART仿真与master130_v7完整实现已启动，结果待续。修改前生成器/dma6_audio存v6_source_before_prefill_fix。

新增plot_audio_response.py，生成audio_demo_assets_1123/fir_response_model.png和SVG，已目视核对无裁切/重叠，标注仅系数理论模型、名义48kHz、显示下限−100dB，不能作实物频响。初赛对照入口补齐23日首次7.264/保留7.222μs口径，保留历史L033/L054数据。性能L054冻结包与37硬件输入不变；24日晚硬截止继续执行。

### L071｜音频V7离线全签核与位流生成；按实物丝印交接接线（2026-11-23）

V7最终全量实现setup/hold/pulse +0.010/+0.045/+2.716ns，失败0；CPU71.724138MHz、数据130MHz不变，仍四路164 FIR DSP（全机167）。资源12631 LUT/8847 FF/18RAMB36/167DSP，音频候选关闭scheduler，不能把与L054的差值当作同功能面积收益；内部+0.1ns余量目标未达。布局中间报告曾显示CPU −0.051ns，因此启动独立CPU clock-margin作业，最终原V7报告已转正，未采用该作业；按准确命令行匹配终止唯一自有进程31716，原DCP未修改，部分目录master130_v7_cpu_margin明确不作交付。

最终原DCP SHA `700731243d4ae7bd6560fe73fa39c6c888911d0c24aeb71ce121f2f05422ee3d`。只读v7_raw_audit、v7_payload_audit完成，均20pF短线负载假设；14组Gray/64位覆盖通过、18BRAM异步地址/EN/WE源0、DRC 0Error/16Warning/120Advisory。M22输入到MMCM的CLOCK_DEDICATED_ROUTE FALSE警告和DSP建议保留，不声称零告警。UART第一级网表只驱动第二级。2324条CDC全部归类，保留FIFO载荷相关CDC1/13 Critical，未装waiver；7FIFO、64位握手快照物理预算通过。ADC外部最大45ns、额外2ns guard、BCLK及输入路由/时钟偏差耦合后，采样余量21.619ns；这是约束/布局模型，不是实测波形。

16个SRAM字节银行全65536B与8856B生产固件、fw128.mem及零填充精确一致。V7功能证据为memory_audio_prefill_1123_v7（64/128/背压，16KB仍1041周期）、perf_audio_prefill_1123_v7（真实CPU音频控制及退出后DMA/FIR）、perf_audio_uart_prefill_1123_v7（真实MMCM/CPU/UART启动和d/a/q/x，明确排除完整p）、audio_prefill_equiv_final_1123_v7（10956160组实际函数对照）。写保护owner_pending_fix_1123_v6的RTL/测试源与V7仍匹配。完整非零串行链路audio_audio_cdc_fix_1123_v4的IO/桥/核心源亦未变化；不把版本号不同的记录冒作新增测量。

check_audio_signoff.py已在真实V7上运行PASS，核对43构建输入未变、同DCP的物理/INIT/CDC/载荷证据、实际时钟、timing覆盖与全部失败端点0，以及UART/宽DMA/CPU/所有权/预填充用例。初次因Vivado成功句为“All user specified timing constraints are met.”而脚本只认短句拒绝，已精确兼容该成功句，未放松计数/时序条件。offline_signoff.json保留证据SHA。之后emit_audio_candidate.tcl重新核查DCP与所有证据SHA、STA/DRC，仅生成离线bit，无硬件操作。

候选bit：`logs/audio_release_master130_v7/soc_board_audio.bit`，3825900B，SHA `89c7ac2419f2ea28a0db831331331727ab4ca485769c391e097b547b189f6123`。生产FW8856B SHA `70b8d38c99650863d0be1c7641e180e59d84a4bdbd5cdb505c5dc150f1675921`，CPUHz71724138、非SimPrintOnly、非AudioSelfTest、无SchedDemo。候选目录包含16个被manifest索引文件（artifact_manifest自身另计）：bit、固件/128mem、签核/源manifest、主要报告、接线快照、已验证normal_L054_rollback.bit及README。是本地候选/回退快照，不是完整源码提交包。board_audio_verified仍false，未下载音频位流、未写SPI Flash。

用户补充实物丝印：DAC主排SCK/BCK/DIN/LCK/GND/“JIN”，按同款资料末针应为VIN；侧排FLT/DEMP/XSMT/FMT/3V3/ROUT/AGND/“LROUT”，末针未按照片核准。ADC左FMY/“MDI”/“MDO”/GND/3.3/+5V，右BCK/OUT/LRC/SCK/GND/3.3V，模拟RIN/未标针/LIN。MDI/MDO按MD1/MD0，FMY为FMT。用户确认DAC背面四组均未焊，所以首轮无需焊：侧排FLT/DEMP/FMT→GND，XSMT→本模块3V3；SCK→GND。ADC MD0/MD1/FMY→GND先设slave/I2S，JP2针1供ADC数字3.3V，稳压5V分给ADC+5V/DACVIN，全部共地；不并接DAC3V3输出与FPGA3V3输出。详细逐针表已更新音频V1引脚与时钟核对.md。

用户说可以从电源分线，但实际OUTPUT电压与JP2针1/2方向尚未回复；这两项为安全接线必需事实，当前模块保持断电，不把文字指导当作实物检查。待用户确认电源/接线完成后，先做候选数字命令/稳态xrun/退出恢复，再接音源低音量旁路→FIR。最后恢复评分L054，并分别归档数字上板与模拟音频结果。P14离线子项可勾选，实物总项仍不勾；24日晚硬截止不变。再次check_release_artifacts PASS，原3镜像/37硬件输入/冻结包不变。

### L072｜材料与截止更新、决赛报告及创新点/PPT/视频脚本（2026-11-24）

用户更新：11月26日只交材料，优化允许持续至12月3日；演示视频可纯串口，在12月3日前完成即可，不必先实现音频。原24日晚全部开发停止的约定撤销，历史L001–L071不改。新安排文档11月26材料与12月3演示安排.md已建立；baseline顶部/当前规则、计划表、README、23日冻结清单及音频当前入口已同步，保留旧日程时明确历史/已替代。当前用户自己接线，说明JP2有把握、电源数控可调；不再重复问针1，实际设置5V/完整接线/上电/模拟效果尚未验收。本轮没有操作JTAG/UART或板卡。

新建doc/报告/决赛技术报告.tex及PDF，13页，采用初赛原稿、P00c边界、L054/L064证据与11月23日performance.json，明确理论/仿真/板测及各窗口。初赛技术报告.tex/PDF未覆盖，源文件git diff为空。新报告含系统图（补充CPU访存）、FIR对称四路、128位DMA/全双工口径、分块/重叠、CDC/复位/计数、性能资源、验收/产物及串口/音频候选边界。音频V7单列未上板/关闭scheduler，P10/FFA/outstanding/缓存/WFI等不冒作已交付，功耗估算不冒作实测。

新建从初赛到决赛的创新点与PPT提纲.md：初赛已有、决赛新增已验收、音频候选逐项区分；附建议10页主体、成绩字幕、常见追问和不可混用的倍数。新增串口演示视频脚本与录制清单.md：启动/p/k/b/e/w镜头、旁白、字幕、日志及真实录屏要求；仅脚本准备，不声称PPT或新视频已经完成。

按PDF技能执行XeLaTeX编译及逐页渲染检查。首次latexmk包装器把等号参数拆分失败，改用xelatex独立参数；初次发现一个转义/表线错误及两页孤行，均修正。最终13页、目录页码稳定、无Overfull/Underfull或缺字警告，13页已渲染目视检查，边界检查无越页文本；修正了k的c73不含额外RAM提交拍，CONT末输出72/DONE73另列。PDF正文关键指标按performance.json格式化核对，源/PDF及材料SHA清单在logs/final_report_20261124/material_manifest.json，原始编译与QA图片同目录。doc/报告/README.md提供当前入口与重编译命令。

本轮不改变RTL、固件、已验收位流或音频候选，正式成绩仍L054。P16b仅“当前报告/创新提纲/视频脚本”可勾选，PPT制作、新视频录制、完整源码提交包及音频实物总项仍不勾选。后续先让用户审阅材料并完成接线；按新时间窗口继续候选优化/板测，新成绩通过后再更新版本与材料。

### L073｜将压缩报告纠正为从头到尾的决赛完整报告（2026-11-24）

用户明确决赛报告必须是完整系统报告，而非补充材料；L072的13页版本范围不足。核对初赛PDF为50页，以未改动的初赛LaTeX为底稿逐章整合，现正式入口 doc/报告/决赛技术报告.tex/PDF 为54页，9章正文、7项附录，保留算法推导、完整模块接口/状态/实现、基础验证矩阵/用例/金标准与寄存器/复现/术语/源码/规范/引脚等内容。旧13页版仅备份于 logs/final_report_20261124/condensed_v1/，不再作为当前报告交付；L072记录作为历史保留。

逐章更新128位DMA/SRAM/合并器/FIR银行、dirty与历史清除、输出BRAM提交、固定块调度页所有权及计数快照；按当前RTL核对并纠正旧稿DSP分组为4个/段、11段，历史链22项；实际宽顶层Crossbar仅CPU入口、DMA经宽分流/合并器直达SRAM/FIR，当前不声称DMA可到UART。UART分频按130MHz数据域，明确主线起始边沿使用同步一级的保留边界；新增AXI Gray/载荷物理预算、共同复位和外部中断软件未完成的说明。系统图改为实际宽顶层连接。性能章以L054/11月23日重复统计重写，理论、仿真、板测、计时窗口与局部改进证据分别说明；未采用FFA/P10、功耗估算、音频V7未实物验收等保持边界。

执行XeLaTeX多遍编译，最终 compile_full10.txt 为54页，目录/交叉引用稳定，无Overfull、缺字、未定义引用或超页浮动警告。基础测试矩阵与问题表改可跨页长表；修正中文路径字体、图示重叠、UART标题及末页孤行。全部54页渲染/目视检查，架构图另以高分辨率检查；文本边界越页0，8项关键成绩文本核对通过。证据见 logs/final_report_20261124/qa_full/qa_full_final.json 与 material_manifest.json；初赛原始tex/PDF的git diff为空，源码SHA保持4dff994ded0a181d9e94fd977bdd6d55fbeb6d1d56b3d921eda7290cc77dbf3c。

报告README、计划表P16b/总项及baseline当前入口已同步；PPT提纲与视频脚本继续沿用L072，未制作新PPT或录制新视频。没有操作JTAG/UART/板卡，没有修改RTL、固件、位流或正式成绩。待用户完成接线后另行开展音频候选实物验收；材料排期仍为11月26日，优化可至12月3日。

### L074｜PPT提纲改为完整作品答辩内容（2026-11-24）

用户再次明确：PPT提纲也须讲完整件作品，不是决赛补充。已重写 doc/决赛/从初赛到决赛的创新点与PPT提纲.md，沿用文件名保持链接兼容，标题改为“完整项目答辩PPT提纲与创新点对照”。主体18页，从封面/任务/整体成果，覆盖完整架构、时钟存储、FIR算法与四路微架构、128位银行适配、六配置共享DMA、分块重叠、系数/历史控制、固件驱动、三层验证、可靠性、性能/资源、串口演示与结论；每页给内容、图/证据及讲解重点。补充12页压缩映射与8类备份页；不是赛方规定页数或时长。

阶段创新对照表移至主体提纲之后作备查，整体叙事不再按“决赛新增①②③”组织。保留当前成绩/口径与常见追问，主线使用L054/11月23日统计，音频仍明确离线候选；核对当前Crossbar仅CPU、宽DMA路由限SRAM/FIR、FIR每4DSP一段共11段/22项历史、72/73/74拍窗口等。18页编号连续性检查通过，材料链接核对通过。报告README、计划表P16b、baseline入口与材料manifest已同步。未生成PPT文件、未改PDF报告、未录制视频、未操作板卡，硬件成绩和镜像保持不变。

### L075｜按赛题整理提交物；纠正PPT超页及核对原提交报告（2026-11-24）

用户要求先按赛题整理决赛提交物，并以提交/技术报告.pdf升级。重新阅读并渲染核对赛题PDF第5–6页10.1/10.2，以及现场赛通知第2–3页。硬要求：最终Doc/PDF各1份≤80页；优化源码ZIP含RTL/TB/C；PPT≤15页；讲解MP4原文8分钟；FPGA功能演示MP4≤5分钟；正文和视频匿名。现场通知另规定11月26日前交材料、提交后避免大量修改、路演10分钟/提问5分钟，12月3日18–20点拷贝PPT，外部文件名含学校。先前L074的18页建议未依据赛题，已撤销；问答内容不得追加隐藏页突破总15页。通知要点中“仅初赛匿名”的旧判断已纠正。

逐字节/哈希证实提交/技术报告.pdf与doc/报告/技术报告.pdf完全相同，均50页，SHA0e805433b422b1eb3f8ce819ab20e953cb8e952491d59c968c982cb75658bd0e；两处原Docx亦完全相同，SHAd1f82d32583b508e0d13703c76cf47127e380e7d69498f862968e0416af26c45。因此L073所用底稿就是原提交报告的同一版本，并非另造补充报告；但旧提交目录尚未同步，新Word缺失，不得称整套材料完成。

新增提交/决赛提交物清单.md：原文条款、6项必交文件状态与最终ZIP、报告逐章升级对照、匿名/计分来源/复现/时长验收及执行顺序。原PPT实际15页，仍初赛内容；旧讲解MP4为383.6秒。video/demo.mp4为382.92秒超5分钟，video_20261017_132439.mp4为150.056秒，仅时长通过、内容和镜像版本未验收。旧源代码ZIP96条记录，比较当前路径67同/27不同/1不存在，不能复用作优化源码包。原总ZIP5个文件，没有单列当前演示。按旧包负责人匹配通知附件1第8页，序号4，建议赛题三+序号4.zip，最终核对报名记录。

建立提交/决赛材料准备，复制当前54页PDF及LaTeX/2张实际引用图片，记录提交状态.json和原6文件SHA，原文件未改。状态PREPARATION_INCOMPLETE，未复制旧Word/PPT/视频填空；新版Doc、源码ZIP、PPT和两类视频尚未完成。当前PDF文本和metadata未出现已知学校/负责人/账户名，其他内容/媒体匿名仍待最终验收；PDF只是同SHA复制，未修改正文，无需新渲染。核对证据在logs/submission_audit_20261124，原文截图已目视检查。

提纲正式改为15页完整作品，8分钟讲解分配合计480秒，封面去身份信息，问答备查另存，现场10分钟另调节讲解。报告README、通知要点、新排期、计划表和baseline入口同步。保留用户转达视频可12月3日前补交的安排，同时写明原文仍要求两类视频，延期不是免交，暂缺须按本校/组委会实际补交口径处理。无对外发送，无硬件操作或RTL/镜像变更。下一步优先补原Word并与完整PDF一致，再更新原15页PPT及优化源码包、两类视频。

### L076｜V7首次上板数字检查通过，电脑模拟音源待转接（2026-11-24）

用户确认FPGA原DC供电运行、外设接线/供电完成；电流澄清为0.01A即10mA。原候选16项产物SHA和43构建输入逐项匹配，check_release_artifacts再次PASS。COM12识别为已知CP210x且可打开。v1发p30秒无任何字节，未执行下载，原因未定；证据保留board_audio_1124_v1。v2先经已知Digilent210251A08870/xc7a100t JTAG重载L054，启动FIR三块长/STREAM/SCHED及p通过；然后首次下载V7候选bit，启动及p/k/e/w全部通过，FIR误差0，故障注入0→5077→0。

脚本logs/board_audio_1124_v2/validate.py；实际位流SHA89c7ac2419f2ea28a0db831331331727ab4ca485769c391e097b547b189f6123，生产FW8856B，CPU71.724138/数据130，scheduler关闭。旁路d第一段IN/OUT74788→272052，滤波a为351960→549756；x成功停止后e恢复自检通过，再旁路d为74560→272480。各steady段约4秒，IN/OUT快照计数一致增长；RX overrun始终0，TX underrun启动累计4并在三段内4→4。不可写全程零欠载，也不是长时测试或外部ADC数据质量证明。数字命令/帧推进与退出恢复PASS，结果JSON/原始串口/Tcl/Vivado日志和摘要同目录。首轮x等待marker在运行前核对为实际AUDIO STOPPED，未因错误marker报告虚假失败。

当前板上实际是V7旁路启用，COM12已释放；不是L054已恢复，当前“正式评分基线”与“板上测试状态”分别记录。L054文件/37硬件源/冻结包未修改，SPI Flash未烧写，原音频候选manifest的offline创建历史也不篡改。未来恢复评分演示须重新下载L054。

用户确认音箱USB接适配器、3.5mm接5102输出孔；1808只有LIN/RIN等排针，电脑音源尚未连接。已给单声道接法：电脑耳机输出→3.5mm TRS转接线L/Tip→ADC LIN、GND/Sleeve→已标ADC GND，R先留空；不用颜色推断，建议明确L/R/GND端子。待用户备好转接线/接好音源，先低音量1kHz旁路试听，再a滤波；现成测试音logs/audio_demo_assets_1123/01_1kHz.wav可用。未实测模拟出声、非零ADC采样、引脚波形/频率、音质或模拟频响；P14总项仍不勾，新增P14d仅数字范围勾选。baseline/计划表/音频当前入口已同步，评分材料仍L054，新报告下一轮Doc/PDF同步时更新音频候选进度。

### L077｜11月26日不加入音频演示、材料列计划准备；恢复L054（2026-11-24）

用户手边无3.5转杜邦，需要采购，确认11月26日先不加音频、报告和PPT提及扩展打算和已有准备。已按此执行：正式性能仍L054/11月23日统计，纯串口演示；音频V7独立扩展，器件/接线/RTL固件/离线签核/首轮板上数字初验可如实介绍，模拟采集、出声、频响与长时稳定性未验收不写成果。用户所见4线/3P产品均无标识，建议优先3P TRS并请商家标L/R/GND；不凭颜色接。无标线需断电万用表通断辨认Tip左/环右/Sleeve地；若无表，买带标识产品。4P可能耳麦或其他映射，须商品定义，CTIA与OMTP地/MIC互换，不能仅由4线判定能直用。

已发送x收到AUDIO STOPPED，然后JTAG重新下载原L054，启动三档FIR/STREAM/SCHED及p/k/b/e全通过，AB err0、HW551 CPU拍，故障注入0→5077→0。恢复日志logs/board_audio_1124_restore_l054；当前实际板上L054、COM12释放，未写SPI Flash。音频V7位流和数字初验历史保留，可待线材到位再加载。单次恢复性能不替代11月23日重复成绩。

报告LaTeX/PDF更新音频扩展章节与摘要、亮点/创新/总结相关状态：数字初验完成、启动4次TX欠载及steady无增量、模拟待验，明确11月26日串口展示。XeLaTeX两遍编译仍54页，compile_audio_policy2.txt无Overfull/缺字/未定义引用/超页浮动，54页重新渲染，检查变化的摘要/目录/亮点/创新/音频/总结页；新QA在logs/final_report_20261124/qa_audio_policy。准备目录中的PDF和编辑源同步；原50页提交稿保留。PPT提纲仍15页总计、480秒，在第14页应用和第15页展望写入音频准备文案，不增加页数；实际PPT文件与必交Word尚未更新。

baseline/计划表/README/音频入口/排期/材料manifest同步，P14整体保持未勾。下一步优先完善Word/PPT/源码包和两类视频，线材到位后再继续模拟验收。

### L078｜报告全文改为评委阅读口径，清除交接与未采用方案（2026-11-24）

用户要求：结果直接呈现，不写采用的镜像/日期；摘要只写完成内容、删除“本文从”及音频V7进度；关键词精简；全文去L054等编号、未实现FFA、六通道误称警告、展示边界与排期。已通改doc/报告/决赛技术报告.tex并重编译PDF，保留9章正文/7项附录完整设计，最终48页。原50页初赛tex/PDF不改，旧54页编辑前版本仅存logs/report_editorial_1124/before.tex/PDF作内部历史。

摘要重写为完成的SoC、四路对称FIR/128位搬运/硬件调度及实测结果，关键词Cortex-M0/FIR/DMA/FPGA四个；核心亮点直接列结果与完成设计。创新章改为对称折叠、宽数据协同、自动分块、共享DMA链式、状态与计数；验证章保留真实测试，调试失败日志表改为实现措施与验证结果；性能章保留准确的CPU/数据周期、数据量、窗口和重复统计，删除日期/版本、无法公平对比的旧数和功耗/失败候选讨论。演示章讲已实现的串口链路；音频仅保留完成的接口设计和应用准备，不在摘要/核心亮点列进度或宣称模拟通过。总结与复现附录清除镜像、Hash/RunTag/工作交接、截止时间。数据/字节使能/共享DMA等真实技术结构和准确计时定义保留，未改写为不存在的功能或整体降面积。

源及PDF全文自动扫描L0xx/V7/FFA/P10/P13、日期、候选/尚未/未完成/未采用/待验/不把/本文从等均无命中，抽查数字结果保持262.42/2016.97/1189.40/7.222及资源值。原系数表十六进制FFA6改为等值小写ffa6，未改数据。XeLaTeX最终compile9.txt，48页，目录/交叉引用稳定，无Overfull/缺字/未定义引用/超页浮动，文本越页0；48页渲染目视检查，修正稀疏尾页和小节标题跨页，接口与测试矩阵页另高分辨率复检。QA与源码/PDF SHA见logs/report_editorial_1124/qa/final.json。

报告目录及提交/决赛材料准备的PDF与编辑源已同步，报告README/提交清单/状态manifest和计划P16b同步页数。所有内部版本、失败记录、硬件证据和未验收事实仍保留baseline，未篡改历史日志。没有修改RTL/固件/位流、没有操作板卡、没有改实际PPT或必交Word。本轮只完成用户要求的LaTeX全文和对应PDF修订。

### L079｜报告术语、架构图与代码排版修订（2026-11-24）

按用户九项意见修订完整LaTeX报告：将“金标准”统一为位精确参考模型（GOLDEN MODEL），并区分参考模型、参考输出和参考系数；删除评分权重组织设计句，替换“算得快”“供得上”等口语；图1采用直斜线重排CPU/DMA路径，消除线条重叠，模块标注为“6通道DMA／128位共享搬运引擎”，六个配置上下文仍共用搬运引擎。修正2.1中文引号，2.8仅保留“简化示意”，伪代码注释统一列44、Verilog尾注释列49，并将代码段保持整块排版。现有架构、算法、调度及波形图完整，无必须由用户补充的新图；可选当前板卡与串口实拍。

最终49页，9章正文/7项附录。XeLaTeX compile14.txt无Overfull、缺字、未定义引用及超页浮动；性能数值、资源数值保持不变，源/PDF禁用词扫描及文本越页检查通过（越页0）。全页渲染并复核架构图与代码页，结果在logs/report_revision_1124b/qa/final.json；原48页前稿存同目录before.tex/PDF。正式PDF、编辑源及准备目录同步，提交状态与材料哈希更新。原初赛报告保持不变，没有修改RTL/固件/位流或操作板卡，未改实际PPT与必交Word。

### L080｜图1改为规整分层架构图（2026-11-24）

用户反馈原图1布局混乱。重新设计为三层四列对齐框图：顶层CPU→AHB/AXI→异步桥→Crossbar；中层APB/UART、SRAM合并器、DMA、FIR合并器；底层SRAM、分块调度器、FIR。模块统一尺寸，Crossbar控制支路用水平干线和垂直分支表达，DMA两路数据访问水平连接，存储/计算及调度连线横平竖直，消除斜线及交叉。保留六通道共享DMA、CPU控制与DMA数据路径的真实架构语义。

XeLaTeX最终compile4.txt，仍49页，编译警告检查及全页文本边界检查通过；图1页高分辨率渲染复核通过。日志、编辑前备份与预览保存在logs/report_architecture_1124/。正式报告与准备目录中的PDF和源文件已同步，材料清单哈希更新。未修改RTL、固件、性能数据或操作板卡。

### L081｜PPT提纲按原稿沿用并恢复独立致谢页（2026-11-24）

用户指出新15页提纲遗漏原稿独立致谢页。已实际修改doc/决赛/从初赛到决赛的创新点与PPT提纲.md：明确以原15页PPT为编辑底稿，沿用视觉风格、章节导航及封面/结束页；原第10—11页验证与可靠性合并为第10页60秒，后续性能/资源/演示前移为第11—13页，第14页总结与展望15秒，第15页独立致谢5秒。致谢文字为“谢谢各位老师，敬请批评指正！”。同步音频说明和所有页码引用，改正口语、GOLDEN MODEL及DMA标题用词，补充原稿内容与新提纲的映射。15页编号和表格连续、讲解分配合计480秒自动检查通过。

本次修改的是提纲文件，实际PPTX仍待更新；未修改报告PDF或硬件文件。原PPT第15页真实文字为“请各位专家批评指正！”，原稿保留不覆盖。修改前提纲备份在logs/ppt_outline_1124_thanks/before.md。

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
