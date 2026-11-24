# 赛题三 · 基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC

本仓库保存项目源码、约束、测试向量、构建与验证脚本，以及赛题原文。报告、PPT、工作日志、视频、提交材料及构建产物仅在本地维护，不纳入仓库。

目标平台为QMTECH悟空V1（XC7A100T-FGG676-2）。除命题指定Cortex-M0核外，AXI互连、DMA、FIR、异步桥、存储控制及UART均为自主设计。系统采用128位数据通路、四路对称FIR、双页缓冲和硬件分块重叠调度；CPU主频71.724138 MHz，数据域130 MHz。独立音频SoC候选位于src/audio，已完成板上数字检查，模拟采集与出声仍待验证。

赛题原文位于[doc/赛题](doc/赛题/)。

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

输出位于`logs/board128_build_readme_candidate/`。当前交付CPU71是从冻结L044 DCP派生的局部clock/INIT ECO；上面是独立全量重建，必须重新通过全部检查，不保证相同布局或时序，不能套用ECO报告。精确派生需保留父DCP和`logs/p09_cpu71_work/`脚本/差异证明（生成物未随Git提供）。源码默认分频0仍保留旧频率，显式CPU分频与固件CpuHz必须配套。构建检查固件行宽、BRAM异步控制结构、setup/hold及全部10组Gray总线约束，失败拒绝生成位流；完整脉宽/DRC/CDC与板测仍需单独审查。`fw.mem`为32位仿真镜像，`fw128.mem`为128位板级镜像，不能混用。

```powershell
./tools/regress_wide.ps1 -Suite memory -RunTag local_memory
./tools/regress_wide.ps1 -Suite fir -RunTag local_fir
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
src/fir/       四路对称FIR及定点算术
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
