# 赛题三 · 基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC

在 QMTECH 悟空 V1（XC7A100T-FGG676-2）上实现 Cortex-M0、四引擎 FIR 和自研 AXI/DMA 系统。除命题指定 CPU 核外，总线互连、DMA、FIR、异步桥及 UART 均为自主设计。

**当前为决赛开发版本，更新日期：2026-11-24。**高带宽数据面已扩展至128位，保留四路 FIR，新增自动分块与计算/搬运重叠。当前已验收CPU为71.724138MHz（较L044提高2.07%），数据域仍为130MHz。

最新安排（L077，2026-11-24）：用户确认11月26日以L054纯串口展示，音频只在报告/PPT中列扩展计划与已完成准备；等模拟转接线到货后再做采集/出声/FIR听测。音频V7已完成离线签核及首次板上数字检查，启动TX欠载4、三段稳态增量0，但模拟未验收。当前已停止音频并JTAG恢复L054，启动/p/k/b/e均通过，COM12已释放，SPI Flash未写。原V7数字测试证据保留logs/board_audio_1124_v2，恢复证据logs/board_audio_1124_restore_l054。

- [决赛技术报告PDF](doc/报告/决赛技术报告.pdf) / [LaTeX源文件](doc/报告/决赛技术报告.tex)：49页完整报告；统一学术表述，图1采用规整分层布局，直接呈现完成设计与实测结果。
- [创新点与PPT提纲](doc/决赛/从初赛到决赛的创新点与PPT提纲.md)：以原PPT为底稿的完整15页提纲，含独立致谢页；讲解分配480秒，实际PPT文件待更新。
- [串口视频脚本](doc/决赛/串口演示视频脚本与录制清单.md) / [最新排期](doc/决赛/11月26材料与12月3演示安排.md)：视频不依赖音频，12月3日前可完成。
- [23日性能冻结与24日截止清单](doc/决赛/23日性能冻结与24日截止清单.md)：最新重复板测、冻结镜像包及音频剩余验收。
- [BASELINE与工作日志](doc/决赛/BASELINE与工作日志.md)：版本、验收证据、产物哈希与后续交接入口。
- [计划表与实施交接](doc/决赛/优化计划勾选表与实施交接.md)：已完成项、候选项及排期。
- [初赛与当前版本对照](doc/决赛/初赛与当前版本对照.md)：功能更新、性能收益、资源代价与计时口径。
- [P09 CPU提频评估](doc/决赛/P09CPU提频评估.md)：分频评估、局部ECO证明、72MHz未采用原因和舍入面积探针。
- [P02跨域与复位收尾记录](doc/决赛/P02跨域与复位收尾记录.md)：Gray约束和复位候选的验收边界。

## 当前版本与验收状态

| 版本 | 状态 | 实现结果 |
|---|---|---|
| **重叠调度版（L033）** | 此前已完整上板验收版本；10次JTAG重新配置启动、19次A/B、10组性能测试及原有演示全部通过 | 13192 LUT / 8831 FF / 18 RAMB36 / 167 DSP；WNS/WHS +0.118/+0.036ns |
| **P02最终版（L044，回退）** | CPU70.270270MHz，24个回归配置、完整审计及自动板测通过 | 12924 LUT / 8876 FF / 18 RAMB36 / 167 DSP；WNS/WHS +0.045/+0.036ns |
| **当前CPU71版（L054）** | CPU71.724138MHz；局部clock/INIT ECO，源/网表/STA/CDC/INIT审计及正常/独立延迟重复板测通过，已恢复正常镜像 | 12924 LUT / 8876 FF / 18 RAMB36 / 167 DSP；WNS/WHS +0.035/+0.036ns |

板上运行第三行CPU71正常版本，旧L044和重叠版保留回退。当前共享MMCM、共同复位的AXI双域P02已完成；18个BRAM地址/EN/WE扇入异步复位源为0，REQP-1839消除，全部Gray及5通道FIFO载荷物理预算通过。内部+0.1ns时序裕量目标仍为机会项。I²S及单样本/四路FIR连接层已完成独立离线链路验证，已形成独立SoC候选并通过部分整机仿真，已完成V7离线时序/CDC/INIT签核及独立候选位流，首次板上数字检查通过，模拟音频采集与出声仍待验收，见[离线验证与上板清单](doc/决赛/音频离线接入验证与上板清单.md)。P10面积候选因最终时序失败未采用，默认rounder已恢复，候选与等价测试独立保留。

音频候选的a/d/q/x控制、仿真结果、失败实现和下一步见[音频SoC候选交接](doc/决赛/音频SoC候选收敛与交接.md)。音频版暂关闭调度器，评分镜像保持L054。

本地产物（`logs/`不入Git）：

- 已验收重叠版：`logs/board128_build_overlap/soc_board128.bit`。
- 当前CPU71正常版：`logs/board128_build_p09_cpu71_eco/soc_board128.bit`。
- P02回退版：`logs/board128_build_p02_margin/soc_board128.bit`。
- 当前正常固件：`logs/firmware_p09_cpu71/fw.bin`，9168B、CpuHz71724138；旧L044/overlap使用`firmware_ab_release_v2/fw.bin`9160B。

位流/固件SHA-256及原始测试记录见baseline L033/L044/L054。克隆仓库后需重新构建；日志、位流、检查点没有随源码提交。

## 当前性能成绩

以下板测数据以**11月23日最终复测、已验收CPU71正常版L054**为准，CPU周期按71.724138MHz换算。MB/s使用十进制单位。

| 指标 | 结果 | 测量口径 |
|---|---|---|
| CPU主频 | **71.724138MHz，较L044 +2.07%** | 实际MMCM M52/D2、CLKOUT0除18.125，固件时基匹配并上板确认 |
| FIR核峰值 | **4样本/数据拍，520MSa/s@130MHz** | 四引擎稳态峰值，含块边界时平均吞吐较低 |
| FIR核块级窗口 | **CONT末输出72周期，3.556样本/拍；RAM提交/DONE73周期，3.507样本/拍** | N256，边沿记分板与P01核对；旧76周期/3.37包含控制总线任务及完成观察开销，窗口变化不算性能提升，见L045 |
| 系统连续FIR | **2016点 / 7.682μs ≈ 262.4MSa/s** | 4×504点，硬件调度中位551 CPU周期，包含搬运/计算/调度 |
| 当前同版CPU/硬件A/B | **3678 / 551 CPU周期；配对加速比中位6.686倍** | 19次，同输入/系数/样本数，逐点一致；不是相对初赛的加速比 |
| 重叠相对串行硬件调度 | **775 → 540 CPU周期；用时−30.32%，吞吐+43.52%** | L030→L033两版同固件、同负载板测中位数；此项保留该次优化的原始对照 |
| DMA引擎带宽 | **8192B / 528数据周期 ≈ 2016.97MB/s** | `k`内部硬件计数窗口，数据域130MHz |
| DMA软件任务带宽 | **8192B / 494 CPU周期 ≈ 1189.4MB/s** | `p` LONG，10次中位数；包含配置、拷贝、轮询，校验在计时外 |
| FIR重触发 | **约188MSa/s** | 504×100点，19227.5 CPU周期（10次中位）；含启动/轮询，无DMA |
| N=256预配置后CPU控制至完成 | **首次7.264μs / 保留系数7.222μs** | 23日独立固件20次误差0；首次中位521周期（范围516–524）、保留10次均518周期；预配置、打包、校验及UART在外，见L064 |
| N=256软件端到端 | **约334.0kSa/s** | 54974 CPU周期；含打包、DMA、校验，排除UART |
| 正确性 | **逐位一致，误差0 LSB** | FIR 64/128/256、STREAM、调度及A/B；故障注入0→5077→0 |

主频改变后按各自Hz比较时间，不能跨频率直接比较CPU周期。相对L044，连续硬件调度与N256延迟基本持平，重触发耗时约−0.95%；不把CPU +2.07%解释成全部指标同比提升。A/B加速为逐次配对比值的中位数，不等于两个独立周期中位数的比值。

A/B计时排除初始CSR配置、输入生成、输出毒化、结果校验和UART；CPU路径运行中的每块配置/轮询计入。系统连续处理吞吐折合约2.02样本/130MHz数据拍，与FIR核峰值/块级吞吐分别报告。7.682μs对应2016点，不能直接与初赛256点延迟比较。

同口径16KB DMA仿真：64位2081周期、1023.5MB/s → 128位1041周期、2046.0MB/s，带宽接近翻倍，两版效率均约98%。读写流并发，带宽按复制的有效字节计算，没有把读写流量相加翻倍。

初赛64位报告中的755MB/s、143MSa/s、183kSa/s及5.9μs均保留在[对照文档](doc/决赛/初赛与当前版本对照.md)，其部分测试窗口与当前不同，不直接计算严格增幅。尚无同条件功耗实测，不能声称功耗已降低。

## 系统架构

- **双时钟域**：CPU与AHB→AXI侧71.724138MHz；互连、SRAM、FIR、DMA数据侧130MHz；五通道异步FIFO桥负责AXI跨域，IRQ走源域寄存和目标域同步。
- **128位数据面、32位控制面**：`axi_merge64`保留历史文件名，已支持64/128位参数化；CPU32位访问与DMA宽突发合并接入SRAM/FIR。
- **DMA**：6个软件公开配置通道共享一个搬运引擎；支持NEXT_CH链式、事件触发、窄拍兼容、最长256拍及4KB边界拆分。调度器另用一个内部私有上下文，不代表7个并行引擎。
- **FIR**：81阶、82抽头，对称折叠为41个唯一系数；四引擎共164个FIR DSP，整机167个DSP；支持独立块清历史、保留系数和CONT连续流。
- **自动调度**：CPU一次提交多块，控制器用双页组织预取、计算、写回；含页所有权、地址依赖保护、背压保持、错误排空和恢复。
- **可靠性**：分域复位释放、源域IRQ寄存、Gray物理约束、FIFO发布协议与载荷预算已验收。按钮复位时MMCM持续运行，逻辑两域共同复位；独立停钟/单端复位及未来音频域未纳入本次验收。CDC报告保留协议跨域分类，不宣称报告零告警。

## 地址映射与串口演示

| 区间/入口 | 功能 |
|---|---|
| `0x0000_0000–0x0000_FFFF` | 64KB片上SRAM，含复位向量、程序和数据 |
| `0x4000_0000–0x4000_0FFF` | FIR页0寄存器、系数及缓冲窗口；调度器寄存器基址`+0x300` |
| `0x4000_1000–0x4000_1FFF` | DMA寄存器；公开通道n基址`+0x100+n*0x20`，n=0…5；计数窗口`+0x200` |
| `0x4000_2000–0x4000_2FFF` | FIR页1缓冲窗口 |
| `0x4001_0000–0x4001_FFFF` | APB区，UART `+0x0000`、GPIO `+0x1000` |

寄存器定义见`src/firmware/fir_hw/fir_regs.h`、`fir_sched.h`、`src/firmware/dma_hw/dma_regs.h`。链式NEXT_CH是配置通道串接，通用内存描述符尚未实现。

悟空V1串口为115200、8N1。带`-SchedDemo`的正常固件上电执行Hello、FIR自检、STREAM和SCHED自检，随后进入命令循环：

| 命令 | 功能 |
|---|---|
| `p` | DMA突发扫描、FIR重触发、软件端到端性能；每项带校验结果 |
| `k` | DMA/FIR数据域硬件计数与自检 |
| `s` | 两块自动调度演示 |
| `b` | 4×504点同负载CPU/硬件调度A/B及逐点校验 |
| `e` | 故障注入，误差0→5077→0 |
| `w` | 方波滤波，WAVE ERR=0与256组输入/输出CSV |
| `h` | 帮助；其他字符回显 |

## 构建与验证

依赖：Vivado2022.2、PowerShell、Python、`arm-none-eabi`工具链，以及本地授权CPU源。以下从仓库根目录执行，使用独立目录保留已验收产物。

```powershell
# 正常AB固件：打印缓冲位于0x3000，代码边界由链接器检查
./tools/build_firmware.ps1 -OutDir logs/firmware_readme -SchedDemo -PrintBase 12288 -CpuHz 71724138

# 按当前71.724MHz从RTL全量构建新候选；不是复用已验收ECO布局
New-Item -ItemType Directory -Force logs/readme_build_work | Out-Null
Push-Location logs/readme_build_work
try {
  & D:/Xilinx/Vivado/2022.2/bin/vivado.bat -mode batch -source ../../tools/build_board_wide.tcl -tclargs 128 bit readme_candidate logs/firmware_readme/fw128.mem 4 1 default none 18.125
} finally { Pop-Location }
```

输出位于`logs/board128_build_readme_candidate/`。当前交付CPU71是从冻结L044 DCP派生的局部clock/INIT ECO；上面是独立全量重建，必须重新通过全部检查，不保证相同布局或时序，不能套用ECO报告。精确派生需保留父DCP和`logs/p09_cpu71_work/`脚本/差异证明（生成物未随Git提供），详见[P09评估](doc/决赛/P09CPU提频评估.md)。源码默认分频0仍保留旧频率，显式CPU分频与固件CpuHz必须配套。构建检查固件行宽、BRAM异步控制结构、setup/hold及全部10组Gray总线约束，失败拒绝生成位流；完整脉宽/DRC/CDC与板测仍需单独审查。`fw.mem`为32位仿真镜像，`fw128.mem`为128位板级镜像，不能混用。

```powershell
./tools/regress_wide.ps1 -Suite memory -RunTag local_memory
./tools/regress_wide.ps1 -Suite fir -RunTag local_fir
./tools/regress_wide.ps1 -Suite audio -RunTag local_audio
python tools/check_release_artifacts.py

# 专用整机A/B仿真固件与回归（区别于正常板用固件）
./tools/build_firmware.ps1 -OutDir logs/firmware_local_ab -SchedAbTest -PrintBase 12288
./tools/regress_wide.ps1 -Suite system -CaseFilter '^soc128_sched$' -RunTag local_ab -FirmwareMem logs/firmware_local_ab/fw.mem -PrintBase 12288 -StreamSamples 504 -SchedAbTest
```

FIR硬件计数c/run截至最终out_fire，不含128位输出RAM提交排空；DONE在最后提交后才有效。P00c核级/单块系统窗口已统一并重复板测，见[计时说明](doc/决赛/P00c性能计时边界.md)。

最终选用实现还需运行只读载荷预算审计；该审计在私有会话移除clock_groups、重建时钟，不写回DCP/bit。每次新实现必须重跑，不能借用旧结果：

```powershell
& D:/Xilinx/Vivado/2022.2/bin/vivado.bat -mode batch -source tools/audit_fifo_payload.tcl -tclargs logs/board128_build_readme_candidate/impl.dcp logs/readme_payload_audit
# 可选布线后裕量优化，生成独立margin目录；随后重做签核/载荷审计/板测
& D:/Xilinx/Vivado/2022.2/bin/vivado.bat -mode batch -source tools/improve_board_margin.tcl -tclargs logs/board128_build_readme_candidate/impl.dcp logs/board128_build_readme_margin
./tools/regress_wide.ps1 -Suite system -CaseFilter '^board_reset$' -RunTag local_board_reset
```

默认Vivado路径为`D:/Xilinx/Vivado/2022.2/bin`；回归脚本可用`-VivadoBin`覆盖。历史单时钟回归入口为`tools/tmp_regress.ps1`。P02最终版24个回归配置（其中FIFO含6组深度/频率比例实例）和完整板测已通过；这些计数不代表全部历史测试台均在本轮重跑。

## 文件夹结构

```text
src/axi/       AXI互连、异步桥/FIFO、DMA、SRAM、FIR wrapper及调度器
src/fir/       四引擎对称FIR及定点算术
src/audio/     I²S RX/TX及单样本/四路FIR连接层，尚未集成SoC
src/uart/      UART
src/soc/       M0 wrapper、双时钟顶层和板级时钟
src/sim/       模块/集成/系统测试台、模型及测试向量
src/firmware/  启动/链接、演示、驱动与寄存器定义
constraints/   板引脚XDC、Gray总线物理约束
tools/        构建、回归、审计与波形工具
doc/决赛/     baseline、计划、对照及验收记录（已入库）
doc/报告/     初赛原稿、决赛技术报告PDF/源与材料（按.gitignore白名单入库）
logs/         本地固件、位流、检查点和原始日志（不入库）
```

## 剩余工作与交付安排

P02当前范围、P00c及CPU71.724MHz的L054已验收，保留11月23日统计/镜像快照。P10等价/整机候选已验证，但最终时序未过，未采用，原rounder已恢复；FFA、多outstanding、缓存、通用内存描述符及完整IRQ/WFI仍为候选。

用户11月24日更新安排：11月26日交材料，优化和音频实物验证可继续至12月3日；演示视频可纯串口、12月3日前完成。当前优先报告/PPT内容与录像脚本，音频V7离线签核完成但未上板，不作为26日材料中的已验收音频成果。详细状态以baseline和新排期为准。

## 许可说明

CPU采用命题指定的ARM Cortex-M0 DesignStart Eval（AT511 r2p0）。按其许可要求，`src/m0-Kernel/`中的CPU RTL及`vendor/`交付包不在本仓库再分发；本地构建需自行放入授权源码。位流、工具链与其他本地生成物按`.gitignore`管理。
