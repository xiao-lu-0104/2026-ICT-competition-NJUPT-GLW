# ICT四邮四电比赛

## 文件夹结构

```
src/
  axi/          自研总线与DMA：ahb2axi.v  axi_crossbar.v  axi_sram_ctrl.v  axi2apb.v  dma6.v  fir_wrap.v
  fir/          FIR 加速器 RTL
  uart/         自研 UART：uart.v
  soc/          soc_top.v  m0_wrap.v
  sim/          测试台 tb_*.v
    model/      总线从设备模型：axi_ram.v
    legacy/     早期模型与测试台：ahb_ram.v  tb_m0.v
  firmware/     固件源码：startup.s  link.ld  main.c  bin2mem.py  fir_hw/  dma_hw/
  m0-Kernel/    ARM Cortex-M0 RTL，只读不修改
doc/            计划与文档，本地保留，不入 Git
project/        Vivado 工程，本地保留，不入 Git
tools/          PDF 提取、会话转录小工具、Vivado 综合脚本、FIR 金标准工具
vendor/         ARM DesignStart 交付包，不入 Git
```

## 简介

本仓库为 ICT 赛题三参赛作品的代码仓库。系统通过M0软核的AHB-Lite Master，经过AHB-AXI总线桥、AXI互连、AXI-APB总线桥，下挂64KB SRAM、6通道DMA、FIR运算单元、UART等外设，实现赛题，总线桥、互连与DMA均为自研模块。

## 地址映射

| 区间                           | 大小 | 设备                                      |
| ------------------------------ | ---- | ----------------------------------------- |
| `0x0000_0000 – 0x0000_FFFF` | 64KB | SRAM，Code 区，复位向量表在 0x0         |
| `0x4000_0000 – 0x4000_0FFF` | 4KB  | FIR 寄存器 + 系数/数据缓冲窗口            |
| `0x4000_1000 – 0x4000_1FFF` | 4KB  | DMA 全局 + 6 通道寄存器                   |
| `0x4001_0000 – 0x4001_FFFF` | 64KB | APB 区：UART`+0x0000`、GPIO `+0x1000` |

## 当前进度

- 已完成：CPU 子系统、AHB-AXI 总线桥、AXI 互连、SRAM 控制器、6 通道 DMA、FIR 加速器、AXI-APB 总线桥、UART、顶层 soc_top 与中断聚合
- 综合预跑通过：0 errors，LUT 6842、BRAM 16、DSP 25，50MHz 时序裕量 2.4ns
- 进行中：自研 FIR C 驱动 fir_demo.c；XDC 待板到编写
- 待开发：上板联调
- 时间节点：板卡 10/5 到货，技术报告 10/19 前提交，初赛截止 10/20

## 仿真

Vivado 图形界面：打开 project/ICT_proj/ICT_proj.xpr，Add Sources 加入测试台与依赖文件，Set as Top 后 Run Simulation；默认只跑 1000ns，要先 Restart 再 Run All。命令行：xvlog 源文件，SystemVerilog 文件加 -sv；再 xelab -timescale 1ns/1ps 顶层 -s 快照；最后 xsim 快照 -runall。FIR 测试台需附 glbl.v 并加 -L unisims_ver。

| 测试台 | 依赖 | 验证内容 |
| --- | --- | --- |
| tb_sram | axi_sram_ctrl | 字节使能、burst、SLVERR、读写并发、背靠背 |
| tb_apb | axi2apb | APB 相位、等待状态、PSLVERR、非法地址 DECERR、ID 回显 |
| tb_uart | uart | 发送时序、回环收发、溢出、中断 |
| tb_crossbar | axi_crossbar model/axi_ram | 仲裁、ID 路由、写冲突、读冲突、错误响应 |
| tb_bridge | ahb2axi model/axi_ram | 桥读写、字节使能、背靠背地址相位 |
| tb_dma | dma6 model/axi_ram | DMA 搬运、链式、4KB 跨界、排队、非法参数报错 |
| tb_fir | fir 全部 RTL | FIR 冲激响应 |
| tb_fir_wrap | fir_wrap fir 全部 RTL | FIR 寄存器访问、系数装载、结果读出 |
| tb_fir_vec | fir 全部 RTL vec_fir/*.hex | 带符号满量程向量回放，与金标准逐位一致 |
| tb_fir_vec_cps1 | fir 全部 RTL vec_fir/*.hex | 同向量在 cps=1（1 样本/周期）满吞吐配置下回放 |
| tb_m0_axi | M0 桥 model/axi_ram | 系统冒烟：Hello 与落盘校验 |
| tb_m0_sram | M0 桥 axi_crossbar axi_sram_ctrl | 系统集成：Hello 与落盘校验 |
| tb_soc_top | soc_top | 全链：Hello + FIR 数据流 + UART 回显 |

## 综合

命令行综合：vivado -mode batch -source tools/synth_soc_top.tcl，器件 xc7a100tfgg484-1，时钟约束 50MHz。资源与时序报告、工程检查点输出在 doc/ 下，本地保留不入库。

## 固件编译

```powershell
cd src/firmware
arm-none-eabi-gcc -mcpu=cortex-m0 -mthumb -Os -Wall -Wextra -ffreestanding -nostdlib -nostartfiles -T link.ld -Ifir_hw -Idma_hw '-Wl,--no-warn-rwx-segments' startup.s main.c fir_hw/fir_demo.c fir_hw/fir_stream.c dma_hw/dma_demo.c -o fw.elf -lgcc
arm-none-eabi-objcopy -O binary fw.elf fw.bin
python bin2mem.py fw.bin fw.mem
# 板级 64b 数据面（P_DW=64 的 SRAM / 顶层 bit 内置镜像）：
python ..\..\tools\bin2mem64.py fw.bin fw64.mem
```

## 设计约定

- 全系统 32bit 小端，WSTRB 为 4bit 字节使能
- AXI4 只用 INCR burst，长度不超过 16 拍，不跨 4KB 边界，无乱序和 outstanding
- AXI ID 为 1bit，0 为 CPU 侧桥，1 为 DMA，从设备按 ID 选择回程主口
- 无 DDR，64KB 片上 SRAM 用 BRAM 推断实现，不例化 IP
- FIR 挂到互连地址 0x4000_0000，滤波完成后拉高 ext_trig 触发 DMA 搬运

## DMA 寄存器

通道 n 基址 = 0x4000_1000 + 0x100 + n*0x20，n 取 0 到 5。

| 偏移 | 名称 | 说明 |
| --- | --- | --- |
| 全局 +0x000 | VER | 只读，值为 0x0001_0006 |
| 全局 +0x004 | GSTATUS | 低 6 位为 busy，bit13 到 bit8 为 done，bit21 到 bit16 为 err |
| 通道 +0x00 | SRC_ADDR | 源地址，4 字节对齐 |
| 通道 +0x04 | DST_ADDR | 目的地址，4 字节对齐 |
| 通道 +0x08 | LEN | 字节数，4 对齐且不小于 4 |
| 通道 +0x0C | CTRL | bit0 启动，bit1 中断使能，bit3 到 bit2 为 burst 拍数，0 表示 1 拍，1 表示 4 拍，2 表示 8 拍，3 表示 16 拍，bit4 源地址自增，bit5 目的地址自增 |
| 通道 +0x10 | STATUS | bit0 为完成，写 1 清除；bit1 为忙，只读；bit2 为出错，写 1 清除 |
| 通道 +0x14 | NEXT_CH | bit3 为链式使能，bit2 到 bit0 为链式目标通道 |
| 通道 +0x18 | TRIG_SEL | 0 为软件触发，1 为链式触发，2 为外部事件触发，ext_trig 上升沿有效 |
