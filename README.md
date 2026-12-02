# 赛题三 · 基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC

本仓库保存项目源码、约束、测试向量、构建与验证脚本，以及赛题原文。报告、PPT、工作日志、视频、提交材料及构建产物仅在本地维护，不纳入仓库。

目标平台为QMTECH悟空V1（XC7A100T-FGG676-2）。除命题指定Cortex-M0核外，AXI互连、DMA、FIR、异步桥、存储控制及UART均为自主设计。系统采用128位数据通路、四路FIR、双页缓冲和硬件分块重叠调度，构建目标为CPU 71.724138 MHz、数据域130 MHz。独立音频SoC位于src/audio，PCM1808采集、PCM5102A播放及2 kHz低通试听已完成。

当前源码支持**82项独立非对称系数模式**，与原41项对称加速模式共用乘法通路。RTL/CPU仿真、物理签核及实物测试均已通过：4次JTAG配置启动，原性能/计数/调度/通用卷积命令各20次，以及MATLAB系数加载、读回、冲激、RMS与CRC拒绝测试。CPU71.724138MHz、数据130MHz；板上对称稳态220/55=4、通用232/116=2 sample/MAC cycle。

赛题原文位于[doc/赛题](doc/赛题/)。

## 系统架构

- **双时钟域**：CPU与AHB→AXI侧71.724138MHz；互连、SRAM、FIR、DMA数据侧130MHz；五通道异步FIFO桥负责AXI跨域，IRQ走源域寄存和目标域同步。
- **128位数据面、32位控制面**：`axi_merge64`保留历史文件名，已支持64/128位参数化；CPU32位访问与DMA宽突发合并接入SRAM/FIR。
- **DMA**：6个软件公开配置通道共享一个搬运引擎；支持NEXT_CH链式、事件触发、窄拍兼容、最长256拍及4KB边界拆分。调度器使用内部私有上下文提交任务。
- **FIR**：81阶、82抽头；通用模式支持82项独立系数，四点组分两拍计算，稳态2 sample/MAC cycle；对称模式折叠为41项预加乘法，稳态4 sample/MAC cycle。两种模式共用164条乘法通路，算术由可综合RTL描述并推断DSP。支持独立块清历史、保留系数和CONT连续流。
- **自动调度**：CPU一次提交多块，控制器用双页组织预取、计算、写回；含页所有权、地址依赖保护、背压保持、错误排空和恢复。
- **可靠性**：设计包含分域复位释放、源域IRQ寄存、Gray物理约束、FIFO发布协议与载荷预算检查。按钮复位时MMCM持续运行，逻辑两域共同复位；当前候选时序、10组Gray及5通道载荷预算、BRAM复位、64KB固件初始化审计已完成。CDC告警按FIFO载荷、指针同步和中断同步逐类审查，保留原始报告。

## 地址映射与串口演示

| 区间/入口 | 功能 |
|---|---|
| `0x0000_0000–0x0000_FFFF` | 64KB片上SRAM，含复位向量、程序和数据 |
| `0x4000_0000–0x4000_0FFF` | FIR页0寄存器、系数及缓冲窗口；调度器寄存器基址`+0x300` |
| `0x4000_1000–0x4000_1FFF` | DMA寄存器；公开通道n基址`+0x100+n*0x20`，n=0…5；计数窗口`+0x200` |
| `0x4000_2000–0x4000_2FFF` | FIR页1缓冲窗口 |
| `0x4001_0000–0x4001_FFFF` | APB区，UART `+0x0000`、GPIO `+0x1000` |

寄存器定义见`src/firmware/fir_hw/fir_regs.h`、`fir_sched.h`、`src/firmware/dma_hw/dma_regs.h`。链式NEXT_CH是配置通道串接，通用内存描述符尚未实现。

通用系数窗口为`0x40000C00 + 4*i`（i=0..81，低16位Q1.15），`FIR_CTRL[5]=1`选择通用模式；原`+0x100`的41项窗口保持兼容。`+0x40/+0x44`新增稳态MAC周期数和有效样本数，统计输出开始后至最后一次输入握手的重叠区间，排除首尾填充与排空：256点时，对称模式220/55=4，通用模式232/116=2；太短而无重叠区间的任务返回0/0。

悟空V1串口为115200、8N1。带`-SchedDemo`的正常固件上电执行Hello、FIR自检、STREAM和SCHED自检，随后进入命令循环：

| 命令 | 功能 |
|---|---|
| `p` | DMA突发扫描、FIR重触发、软件端到端性能；每项带校验结果 |
| `k` | DMA/FIR数据域硬件计数与自检 |
| `s` | 两块自动调度演示 |
| `b` | 4×504点同负载CPU/硬件调度A/B及逐点校验 |
| `e` | 故障注入，误差0→5077→0 |
| `w` | 方波滤波，WAVE ERR=0与256组输入/输出CSV |
| `g` | 82个非对称系数、256点输入的DMA/FIR/回存及C参考自检 |
| `c` | 加载82项系数，CRC32、逐项读回与冲激校验；对称系数自动选4样本/拍，其余选2样本/拍 |
| `t` | PC模拟采样输入至对应UART输出的独立延迟测量 |
| `h` | 帮助；其他字符回显 |

```powershell
# MATLAB导出的82个有符号Q1.15整数，串口由脚本独占
python tools/load_fir_coefficients.py coeff_q15.csv --port COM12 --capture-wave logs/custom/wave.csv
python tools/check_fir_rrmse.py coeff_q15.csv logs/custom/wave.csv --output logs/custom/precision.json
python tools/measure_uart_latency.py --port COM12 --runs 10 --output logs/uart_latency/results.json
python tools/test_fir_compliance.py
```

`w`按当前实际系数核对，支持通用与自定义对称滤波器；`g`结束及`k`固定参考测试会恢复原系数。精度指标按相对均方根误差小于0.1%计算，同时保留位精确比较。核内稳态吞吐按MAC时钟统计；任务执行时间与PC/USB/UART输入输出延迟分别报告。新命令需使用相应新版串口固件，音频演示固件保持独立。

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

输出位于`logs/board128_build_readme_candidate/`。当前通用系数版来自新源码完整综合及全新布局布线，另经只读审计和上板验收；此前CPU71的局部clock/INIT ECO属于旧对称版历史实现。任何重新构建均须独立签核，不能套用已有时序报告。源码默认分频0仍保留旧频率，显式CPU分频与固件CpuHz必须配套。构建检查固件行宽、BRAM异步控制结构、setup/hold及全部10组Gray总线约束，失败拒绝生成位流；完整脉宽/DRC/CDC与板测仍需单独审查。`fw.mem`为32位仿真镜像，`fw128.mem`为128位板级镜像，不能混用。

```powershell
./tools/regress_wide.ps1 -Suite memory -RunTag local_memory
./tools/regress_wide.ps1 -Suite fir -RunTag local_fir
./tools/build_firmware.ps1 -OutDir logs/firmware_general_test -GeneralTest -PrintBase 12288 -CpuHz 71724138
./tools/regress_wide.ps1 -Suite perf -CaseFilter '^general_cpu_uart$' -RunTag local_general -FirmwareMem logs/firmware_general_test/fw.mem -PrintBase 12288
./tools/regress_wide.ps1 -Suite audio -RunTag local_audio
python tools/check_release_artifacts.py

# 专用整机A/B仿真固件与回归（区别于正常板用固件）
./tools/build_firmware.ps1 -OutDir logs/firmware_local_ab -SchedAbTest -PrintBase 12288
./tools/regress_wide.ps1 -Suite system -CaseFilter '^soc128_sched$' -RunTag local_ab -FirmwareMem logs/firmware_local_ab/fw.mem -PrintBase 12288 -StreamSamples 504 -SchedAbTest
```

FIR硬件计数c/run截至最终out_fire，不含128位输出RAM提交排空；DONE在最后提交后才有效。P00c核级/单块系统窗口已统一并重复板测。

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
src/fir/       四路FIR、通用/对称两种计算方式及定点算术
src/audio/     I²S接口、音频固件及独立音频SoC候选
src/uart/      UART
src/soc/       M0 wrapper、双时钟顶层和板级时钟
src/sim/       模块/集成/系统测试台、模型及测试向量
src/firmware/  启动/链接、演示、驱动与寄存器定义
constraints/   板引脚XDC、时序及Gray总线物理约束
tools/         构建、回归、审计与波形工具
doc/赛题/      赛题原文
```

## 许可说明

CPU采用命题指定的ARM Cortex-M0 DesignStart Eval（AT511 r2p0）。按其许可要求，`src/m0-Kernel/`中的CPU RTL及`vendor/`交付包不在本仓库再分发；本地构建需自行放入授权源码。位流、工具链与其他本地生成物按`.gitignore`管理。

### 拍摄助手

串口演示固件运行时，先释放串口工具对COM12的占用，再从仓库根目录执行`python tools/demo.py wave`、`sym`、`asym`、`crc`或`latency`。系数及MATLAB脚本位于`tools/demo_coefficients`，测量保存在`logs/manual_demo`。先重新下载串口程序并拍默认wave，再加载自定义系数；2kHz低通会衰减P=12方波的基频，非对称测试输出随其系数变化。音频测试使用独立已验证配置。
