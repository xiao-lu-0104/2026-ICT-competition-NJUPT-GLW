# 赛题三 · 基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC

在 XC7A100T 上实现以 Cortex-M0 为 CPU、81 阶 FIR 四引擎加速器为核心的 SoC。
除命题指定的 CPU 核外，**AXI 总线互连、6 通道 DMA、FIR 加速器、五通道异步桥均为自研**。
已完成全链路软硬协同与板级实机验证（初赛提交仓库）。

决赛当前交接入口：[BASELINE 与工作日志](doc/决赛/BASELINE与工作日志.md)；任务进度和编码思路见 [优化计划勾选表与实施交接](doc/决赛/优化计划勾选表与实施交接.md)。2026-11-15 新版 128 位板测：STREAM 4×504 / 3858 CPU 周期；8 KB LONG 约 1186.916 MB/s（含配置/轮询，数据校验通过）。下表保留原 64 位版本指标，不能与新版产物混用。

## 关键指标

| 指标 | 结果 | 口径 |
|---|---|---|
| FIR 吞吐 | **3.37 samples/cycle**（峰值 4）@130 MHz ≈ 438 MSa/s | 核级逐拍仿真（N=256 块级） |
| DMA 带宽 | **1.02 GB/s**（98% 效率）｜板上 8 KB 实测 **755 MB/s** | 仿真纯转移 ｜ 板级 burst16 长笔 |
| 主频 | CPU **70.27 MHz** ｜ 数据域 MAC **130.000 MHz** | MMCM VCO 1300，÷18.5 / ÷10 |
| 全链延迟 | **5.9 µs**（765 拍，256 点长笔块） | 系统仿真 |
| 误差 | **0 LSB**（验收线 32；64/128/256 三档块长、流式乒乓 A/B） | 固件自检 + 三方对拍 |
| 资源（板级镜像） | LUT 11431（18.0%）｜FF 7031（5.5%）｜BRAM 16｜DSP 167（69.6%） | XC7A100T 实现后 |
| 验证 | **29 个测试台 / 13 套例行回归**；RTL / 固件 / Python 金标准三方对拍 | 综合与实现 0 错误 0 关键警告 |

## 文件夹结构

```
src/
  axi/          自研总线与 DMA：ahb2axi.v  axi_crossbar.v  axi_sram_ctrl.v  axi2apb.v
                dma6.v（单引擎+6 配置集+链式/ext_trig）axi_merge64.v  fir_wrap.v
  fir/          自研 FIR 核：81 阶对称折叠、四相位四引擎、DSP48E1 级联链
  uart/         自研 UART：uart.v
  soc/          系统顶层：soc_top.v  soc_top_dual.v  soc_top_dual64.v  soc_top_board64.v
                m0_wrap.v  clk_gen_70m.v  clk_gen_dual64.v  clk_gen_dual64_130.v
                axi_async_bridge.v（五通道格雷码异步桥）
  sim/          29 个测试台 tb_*.v（模块级 / 集成级 / 系统级）
    model/      总线从设备模型：axi_ram.v
    legacy/     早期模型与测试台：ahb_ram.v  tb_m0.v
  firmware/     固件源码：startup.s  link.ld  main.c  bin2mem.py  fir_hw/  dma_hw/
  m0-Kernel/    ARM Cortex-M0 RTL（本地保留，不入库）
doc/            设计/报告/示意图，本地保留，不入库（白名单见 .gitignore）
tools/          综合/实现/回归脚本、Python 金标准（fir_golden.py）、波形工具
vendor/         ARM DesignStart 交付包，版权限制，不入库
提交/ video/    初赛提交材料与视频素材，本地保留，不入库
```

## 系统架构

- **双时钟域**：CPU 域 70.27 MHz（M0 + AHB→AXI 桥 + Crossbar），数据域 130.000 MHz（SRAM / FIR / DMA）；
  两域间只允许两条跨域路径——主数据走自研**五通道异步跨域桥**（格雷码异步 FIFO + 2FF 同步 + W 通道 AW 门控），中断走 2FF 同步
- **双主互连**：2×4 Crossbar（CPU 桥 / DMA × SRAM / FIR / DMA 寄存器 / APB），独立译码、轮询仲裁、ID 精确回程；
  `axi_merge64` 把 CPU 32 位单拍与 DMA 64 位突发合并接入 64 位从口
- **DMA**：单搬运引擎 + 6 组独立配置集；硬件链式 NEXT_CH、外部事件触发（**FIR done 上升沿直驱 ext_trig**），
  构成"搬运 → 计算 → 搬运"全硬件接力；单笔 ≤256 拍，自动按 4 KB 边界拆分
- **中断**：DMA 六通道各一根 → IRQ0–5，UART → IRQ6，跨域 2FF 电平同步进 M0；固件演示采用轮询（中断通路已硬件就绪并有 TB 验证）

## 地址映射

| 区间 | 大小 | 设备 |
|---|---|---|
| `0x0000_0000 – 0x0000_FFFF` | 64KB | SRAM，Code 区，复位向量表在 0x0 |
| `0x4000_0000 – 0x4000_0FFF` | 4KB | FIR 寄存器 + 系数/数据缓冲窗口 |
| `0x4000_1000 – 0x4000_1FFF` | 4KB | DMA 全局 + 6 通道寄存器 |
| `0x4001_0000 – 0x4001_FFFF` | 64KB | APB 区：UART `+0x0000`、GPIO `+0x1000` |

## 板级与串口演示（QMTECH 悟空核心板 XC7A100T，115200 8N1）

上电自检：`Hello` → `FIR N=64/128/256 err=0` → `FIR DEMO PASS` → `STREAM ... PASS`，之后进入命令循环：

| 命令 | 功能 | 关键输出 |
|---|---|---|
| `p` | 板载性能报告（SysTick 硬件计时） | burst 扫描 307/546/652/**755 MB/s**；FIRCORE **143 MSa/s**；端到端 kSa/s |
| `e` | 故障注入自检 | err `0 → 5077 → 0`（改坏系数→恢复） |
| `w` | **滤波实测演示**：周期 12 方波进 → 基波正弦出 | `WAVE ERR=0`（256 点与金标准逐点一致）+ 256 组 `入,出` CSV |
| `h` | 帮助 | 命令列表 |

`w` 的波形可用 `python tools/plot_serial_wave.py COMx` 自动抓取并作图（方波进/正弦出，−95.8 dB 三次谐波抑制）。

## 仿真与回归

```powershell
pwsh tools/tmp_regress.ps1        # 13 套回归（单时钟 10 套 + quad 三套），全部 ALL PASS
```

命令行单跑：`xvlog`（FIR 相关加 `glbl.v`）→ `xelab -timescale 1ns/1ps <top> [glbl] -L unisims_ver` → `xsim <snapshot> -runall`。

## 综合 / 实现

```powershell
vivado -mode batch -source tools/synth_soc_top.tcl      # 标准 64 位实现（CPU 70 / 数据域 130 MHz）
vivado -mode batch -source tools/impl_soc_top.tcl
vivado -mode batch -source tools/tmp_build_board64_130m.tcl   # 板级 130 MHz bit（内置固件镜像 fw64.mem）
```

## 固件编译

决赛 128 位 / 130 MHz 板级配置推荐从项目根目录执行 `./tools/build_firmware.ps1`：生成独立的 `logs/firmware_native504/` 镜像，CPU 换算频率为 70.27027 MHz，STREAM 为 504 样本，不覆盖旧固件。实现和验证记录见 [第二轮软件优化与板上记录](doc/决赛/第二轮软件优化与板上记录.md)。

下面的手工命令采用默认 70 MHz 软件时基；用于其他 MMCM 配置时需要显式覆盖 `FW_CPU_HZ`。固件必须留在 `0x2000` 打印区之前，链接器会检查这一边界。

```powershell
cd src/firmware
arm-none-eabi-gcc -mcpu=cortex-m0 -mthumb -Os -flto -Wall -Wextra -ffunction-sections -fdata-sections -ffreestanding -nostdlib -nostartfiles -T link.ld -Ifir_hw -Idma_hw '-Wl,--gc-sections,--no-warn-rwx-segments' startup.s main.c fir_hw/fir_demo.c fir_hw/fir_stream.c dma_hw/dma_demo.c -o fw.elf -lgcc
arm-none-eabi-objcopy -O binary fw.elf fw.bin
python bin2mem.py fw.bin fw.mem
# 板级 64b 数据面（P_DW=64 的 SRAM / 顶层 bit 内置镜像）：
python ..\..\tools\bin2mem64.py fw.bin fw64.mem
```

## 设计约定

- 全系统小端；控制面 32 位（WSTRB 4 bit），**数据面 64 位**（DMA 经 `axi_merge64` 直连 64 位 SRAM/FIR）
- AXI4 INCR burst；长笔模式单笔 ≤256 拍、自动按 4 KB 边界拆分；ID 1 bit（0=CPU 桥、1=DMA），按 ID 选择回程主口
- 无 DDR，64 KB 片上 SRAM 用 BRAM 推断实现，不例化 IP
- FIR 挂 0x4000_0000；完成脉冲 `o_done` 直连 DMA `ext_trig`（同域直连，无同步器）
- 数字口径：3.37 samples/cycle 与 1.02 GB/s 为逐拍仿真；755 MB/s、143 MSa/s 为板级 SysTick 实测

## DMA 寄存器

通道 n 基址 = 0x4000_1000 + 0x100 + n*0x20，n 取 0 到 5。

| 偏移 | 名称 | 说明 |
| --- | --- | --- |
| 全局 +0x000 | VER | 只读，值为 0x0001_0006 |
| 全局 +0x004 | GSTATUS | 低 6 位为 busy，bit13 到 bit8 为 done，bit21 到 bit16 为 err |
| 通道 +0x00 | SRC_ADDR | 源地址，4 字节对齐 |
| 通道 +0x04 | DST_ADDR | 目的地址，4 字节对齐 |
| 通道 +0x08 | LEN | 字节数，4 对齐且不小于 4 |
| 通道 +0x0C | CTRL | bit0 启动，bit1 中断使能，bit3-2 为 burst 拍数（0/1/2/3 → 1/4/8/16），bit4/bit5 源/目的自增，bit6 长笔模式（≤256 拍） |
| 通道 +0x10 | STATUS | bit0 完成、bit2 出错（均写 1 清除）；bit1 忙（只读） |
| 通道 +0x14 | NEXT_CH | bit3 链式使能，bit2-0 链式目标通道 |
| 通道 +0x18 | TRIG_SEL | 0 软件触发，1 链式触发，2 外部事件触发（ext_trig 上升沿有效） |

## 许可说明

CPU 采用命题指定的 ARM Cortex-M0 DesignStart Eval（AT511 r2p0）。按其许可要求，
该 IP 的 RTL（`cortexm0ds_logic.v` / `CORTEXM0INTEGRATION.v`）及 `vendor/` 交付包
不在本仓库中再分发；本地构建时需自行放入。
