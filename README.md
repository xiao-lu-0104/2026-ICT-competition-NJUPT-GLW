# 赛题三 · 基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC

在 QMTECH 悟空 V1（XC7A100T-FGG676-2）上实现 Cortex-M0、四引擎 FIR 和自研 AXI/DMA 系统。除命题指定 CPU 核外，总线互连、DMA、FIR、异步桥及 UART 均为自主设计。

**当前为决赛开发版本，更新日期：2026-11-18。**高带宽数据面已扩展至128位，保留四路 FIR，新增自动分块与计算/搬运重叠。CPU为70.270270MHz，数据域为130MHz。

- [BASELINE与工作日志](doc/决赛/BASELINE与工作日志.md)：版本、验收证据、产物哈希与后续交接入口。
- [计划表与实施交接](doc/决赛/优化计划勾选表与实施交接.md)：已完成项、候选项及排期。
- [初赛与当前版本对照](doc/决赛/初赛与当前版本对照.md)：功能更新、性能收益、资源代价与计时口径。
- [P02跨域与复位收尾记录](doc/决赛/P02跨域与复位收尾记录.md)：Gray约束和复位候选的验收边界。

## 当前版本与验收状态

| 版本 | 状态 | 实现结果 |
|---|---|---|
| **重叠调度版（L033）** | 最近完整上板验收版本；10次JTAG重新配置启动、19次A/B、10组性能测试及原有演示全部通过 | 13192 LUT / 8831 FF / 18 RAMB36 / 167 DSP；WNS/WHS +0.118/+0.036ns |
| **工作区SRAM同步复位候选（L036–L037）** | 22个回归用例、完整实现及固件初值审计通过，**尚未上板** | 13242 LUT / 8499 FF / 18 RAMB36 / 167 DSP；WNS/WHS +0.049/+0.036ns |

工作区源码对应第二行候选，不能直接视为已板测镜像。当前板卡暂不在手边，上板待恢复；正式性能成绩继续采用L033。候选仍有上游读地址引起的BRAM异步控制告警，P02整体未关闭。I²S为独立原型，尚未集成到SoC或完成音频实物验收。

本地产物（`logs/`不入Git）：

- 已验收重叠版：`logs/board128_build_overlap/soc_board128.bit`。
- 复位候选：`logs/board128_build_p02_reset/soc_board128.bit`。
- 正常固件：`logs/firmware_ab_release_v2/fw.bin`，9160B；两版使用同一固件。

位流/固件SHA-256及原始测试记录见baseline L033/L037。克隆仓库后需重新构建；日志、位流、检查点没有随源码提交。

## 当前性能成绩

以下板测数据属于**已验收重叠版L033**，CPU周期按70.270270MHz换算。MB/s使用十进制单位。

| 指标 | 结果 | 测量口径 |
|---|---|---|
| FIR核峰值 | **4样本/数据拍，520MSa/s@130MHz** | 四引擎稳态峰值，含块边界时平均吞吐较低 |
| FIR核块级参考 | **N=256，76数据周期，3.37样本/拍** | 原有CONT块级仿真口径，复位候选回归保持一致；独立硬件计数72/73拍的边界另行核对 |
| 系统连续FIR | **2016点 / 7.685μs ≈ 262.3MSa/s** | 4×504点，硬件调度中位540 CPU周期，包含搬运/计算/调度 |
| 当前同版CPU/硬件A/B | **3619 / 540 CPU周期，约6.70倍** | 19次，同输入/系数/样本数，逐点一致；不是相对初赛的加速比 |
| 重叠相对串行硬件调度 | **775 → 540 CPU周期；用时−30.32%，吞吐+43.52%** | 后期两版同固件、同负载板测中位数 |
| DMA引擎带宽 | **8192B / 528数据周期 ≈ 2016.97MB/s** | `k`内部硬件计数窗口，数据域130MHz |
| DMA软件任务带宽 | **8192B / 485 CPU周期 ≈ 1187MB/s** | `p` LONG，10次中位数；包含配置、拷贝、轮询，校验在计时外 |
| FIR重触发 | **约186MSa/s** | 504×100点，19019 CPU周期；含启动/轮询，无DMA |
| N=256软件端到端 | **约333.6kSa/s** | 53929 CPU周期；含打包、DMA、校验，排除UART |
| 正确性 | **逐位一致，误差0 LSB** | FIR 64/128/256、STREAM、调度及A/B；故障注入0→5077→0 |

A/B计时排除初始CSR配置、输入生成、输出毒化、结果校验和UART；CPU路径运行中的每块配置/轮询计入。系统连续处理吞吐折合约2.02样本/130MHz数据拍，与FIR核峰值/块级吞吐分别报告。7.685μs对应2016点，不能直接与初赛256点延迟比较。

同口径16KB DMA仿真：64位2081周期、1023.5MB/s → 128位1041周期、2046.0MB/s，带宽接近翻倍，两版效率均约98%。读写流并发，带宽按复制的有效字节计算，没有把读写流量相加翻倍。

初赛64位报告中的755MB/s、143MSa/s、183kSa/s及5.9μs均保留在[对照文档](doc/决赛/初赛与当前版本对照.md)，其部分测试窗口与当前不同，不直接计算严格增幅。尚无同条件功耗实测，不能声称功耗已降低。

## 系统架构

- **双时钟域**：CPU与AHB→AXI侧70.270270MHz；互连、SRAM、FIR、DMA数据侧130MHz；五通道异步FIFO桥负责AXI跨域，IRQ走源域寄存和目标域同步。
- **128位数据面、32位控制面**：`axi_merge64`保留历史文件名，已支持64/128位参数化；CPU32位访问与DMA宽突发合并接入SRAM/FIR。
- **DMA**：6个软件公开配置通道共享一个搬运引擎；支持NEXT_CH链式、事件触发、窄拍兼容、最长256拍及4KB边界拆分。调度器另用一个内部私有上下文，不代表7个并行引擎。
- **FIR**：81阶、82抽头，对称折叠为41个唯一系数；四引擎共164个FIR DSP，整机167个DSP；支持独立块清历史、保留系数和CONT连续流。
- **自动调度**：CPU一次提交多块，控制器用双页组织预取、计算、写回；含页所有权、地址依赖保护、背压保持、错误排空和恢复。
- **可靠性**：已有分域复位释放、源域IRQ寄存和Gray指针物理约束。FIFO RAM协议归类、BRAM上游复位路径及部分复位边界仍待收尾，时序通过不等于CDC审查全部完成。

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
./tools/build_firmware.ps1 -OutDir logs/firmware_readme -SchedDemo -PrintBase 12288

# 当前工作区候选的完整128位实现；并非重建已板测overlap旧源码
New-Item -ItemType Directory -Force logs/readme_build_work | Out-Null
Push-Location logs/readme_build_work
try {
  & D:/Xilinx/Vivado/2022.2/bin/vivado.bat -mode batch -source ../../tools/build_board_wide.tcl -tclargs 128 bit readme_candidate logs/firmware_readme/fw128.mem 4 1
} finally { Pop-Location }
```

输出位于`logs/board128_build_readme_candidate/`。构建检查固件行宽、setup/hold及全部10组Gray总线约束，失败拒绝生成位流；完整脉宽/DRC/CDC与板测仍需单独审查。`fw.mem`为32位仿真镜像，`fw128.mem`为128位板级镜像，不能混用。

```powershell
./tools/regress_wide.ps1 -Suite memory -RunTag local_memory
./tools/regress_wide.ps1 -Suite fir -RunTag local_fir
./tools/regress_wide.ps1 -Suite audio -RunTag local_audio

# 专用整机A/B仿真固件与回归（区别于正常板用固件）
./tools/build_firmware.ps1 -OutDir logs/firmware_local_ab -SchedAbTest -PrintBase 12288
./tools/regress_wide.ps1 -Suite system -CaseFilter '^soc128_sched$' -RunTag local_ab -FirmwareMem logs/firmware_local_ab/fw.mem -PrintBase 12288 -StreamSamples 504 -SchedAbTest
```

默认Vivado路径为`D:/Xilinx/Vivado/2022.2/bin`；回归脚本可用`-VivadoBin`覆盖。历史单时钟回归入口为`tools/tmp_regress.ps1`。当前候选的22个通过用例不包含尚未进行的板测，也不代表全部历史测试台均在本轮重跑。

## 文件夹结构

```text
src/axi/       AXI互连、异步桥/FIFO、DMA、SRAM、FIR wrapper及调度器
src/fir/       四引擎对称FIR及定点算术
src/audio/     独立I²S RX/TX原型，尚未集成SoC
src/uart/      UART
src/soc/       M0 wrapper、双时钟顶层和板级时钟
src/sim/       模块/集成/系统测试台、模型及测试向量
src/firmware/  启动/链接、演示、驱动与寄存器定义
constraints/   板引脚XDC、Gray总线物理约束
tools/        构建、回归、审计与波形工具
doc/决赛/     baseline、计划、对照及验收记录（已入库）
doc/报告/     初赛技术报告与材料（按.gitignore白名单入库）
logs/         本地固件、位流、检查点和原始日志（不入库）
```

## 剩余工作与交付安排

优先关闭P02可靠性问题，再按收益选择一个后续性能优化。FFA、多outstanding、输入BRAM重组、缓存、完整IRQ/WFI和通用内存描述符仍为候选，不计入已实现功能。计划23日前完成性能/可靠性收尾与复测冻结，24日测试音频，25–26日整理材料并于26日提交。详细状态以baseline和计划表为准。

## 许可说明

CPU采用命题指定的ARM Cortex-M0 DesignStart Eval（AT511 r2p0）。按其许可要求，`src/m0-Kernel/`中的CPU RTL及`vendor/`交付包不在本仓库再分发；本地构建需自行放入授权源码。位流、工具链与其他本地生成物按`.gitignore`管理。
