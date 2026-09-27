# 赛题三：带高阶 FIR 数字滤波器的 SoC 处理器设计（ICT 大赛 · 飞腾命题）

以 **ARM Cortex-M0（DesignStart）** 为 CPU，自研 **AHB→AXI 桥 / AXI 互连（crossbar）/ AXI→APB 桥 / 6 通道 DMA / 81 阶 FIR 加速器**，目标在 FPGA 上跑通完整演示链路：

> CPU 配置 FIR 系数 → DMA 搬运激励 → FIR 滤波 → DMA 回写 → CPU 读回校验 → UART 上报 PC

- 目标器件：Artix-7 `xc7a100t`（Vivado 2022.2 / XSim）
- 全系统 32bit 小端；无 DDR，指令 / 数据统一放在 64KB 片上 SRAM（BRAM 推断，不例化 IP）

## 系统架构

```
 Cortex-M0 ──AHB── ahb2axi ────AXI(M0)────┐
                                          ├── AXI crossbar 2×4 ──┬── axi_sram_ctrl → 64KB SRAM   0x0000_0000
 dma6 ──────────AXI(DMA Master)───────────┘                      ├── FIR 加速器（寄存器+缓冲窗口） 0x4000_0000
                                                                 ├── DMA 寄存器从口               0x4000_1000
                                                                 └── axi2apb → UART / GPIO        0x4001_0000
```

## 地址映射

| 区间                           | 大小 | 设备                                      |
| ------------------------------ | ---- | ----------------------------------------- |
| `0x0000_0000 – 0x0000_FFFF` | 64KB | SRAM（Code 区，复位向量表在 0x0）         |
| `0x4000_0000 – 0x4000_0FFF` | 4KB  | FIR 寄存器 + 系数/数据缓冲窗口            |
| `0x4000_1000 – 0x4000_1FFF` | 4KB  | DMA 全局 + 6 通道寄存器                   |
| `0x4001_0000 – 0x4001_FFFF` | 64KB | APB 区：UART`+0x0000`、GPIO `+0x1000` |

> DMA 通道 n 的寄存器基址 = `0x4000_1000 + 0x100 + n*0x20`（n = 0..5）。

## 目录结构

```
doc/           计划 / 设计方案 / 报告草稿 / 会话归档（本地保留，不入 Git；例外：赛题原文 PDF 已入库）
project/       Vivado 工程（本地保留，不入 Git）
src/
  axi/         自研总线与 DMA：ahb2axi.v（AHB→AXI 桥）、dma6.v（6 通道 DMA）
  soc/         m0_wrap.v（M0 例化与信号固定）
  sim/         仿真模型与测试台：axi_ram.v / ahb_ram.v / tb_m0.v / tb_bridge.v / tb_dma.v / tb_m0_axi.v
  firmware/    固件源码：startup.s / link.ld / main.c / bin2mem.py（fw.mem 为编译产物）
  m0-Kernel/   ARM Cortex-M0 RTL（许可限制：只读、不进提交物）
tools/         PDF 提取 / 会话转录小工具
vendor/        ARM DesignStart 交付包（许可限制，不入 Git）
```

## 快速上手

### 跑仿真（命令行 XSim，最常用）

```powershell
$env:Path = 'D:\Xilinx\Vivado\2022.2\bin;' + $env:Path   # 非 PATH 安装先加；路径按本机调整
xvlog <依赖 .v> <测试台 .v>
xelab -timescale 1ns/1ps <测试台> -s sim_snap            # 涉及 ARM RTL 时必须 -timescale
xsim sim_snap -runall

# 例：DMA 回归（一行搞定）
xvlog src/axi/dma6.v src/sim/axi_ram.v src/sim/tb_dma.v; xelab tb_dma -s tb_dma_sim; xsim tb_dma_sim -runall
```

Vivado GUI：打开 `project/ICT_proj/ICT_proj.xpr` → **Add Sources** 加测试台及其依赖（simulation sources）→ 右键测试台 **Set as Top** → **Run Behavioral Simulation** → 波形窗口点 **Run All**（只跑了 1000ns 就先 **Restart** 再 Run All）。

### 编译固件（改完 C 代码）

```powershell
cd src/firmware
arm-none-eabi-gcc -mcpu=cortex-m0 -mthumb -Os -Wall -Wextra -ffreestanding -nostdlib -nostartfiles -T link.ld startup.s main.c -o fw.elf
arm-none-eabi-objcopy -O binary fw.elf fw.bin
python bin2mem.py fw.bin fw.mem
```

### 测试台一览

| 测试台 | 依赖 | 验证内容 | 状态 |
| --- | --- | --- | --- |
| `tb_m0` | m0_wrap + ahb_ram | M0 取指执行 + 伪 printf 打印 `Hello` | ✅ |
| `tb_bridge` | ahb2axi + axi_ram | 桥：字 / 字节 / 半字 WSTRB、读回、背靠背地址相位 | ✅ |
| `tb_dma` | dma6 + axi_ram | DMA 7 用例：搬运 / 链式 / 4KB 跨界 / 排队 / 非法参数 | ✅ |
| `tb_m0_axi` | M0 + 桥 + axi_ram | 系统冒烟：Hello + 0x2000 落盘校验 | ✅ |

## 当前进度

| 模块 | 状态 |
| --- | --- |
| CPU 子系统（M0 wrapper + 固件 + 伪 printf） | ✅ |
| AHB→AXI 桥（含 M0 背靠背取指） | ✅ |
| 6 通道 DMA + 行为级 AXI RAM 模型 | ✅ |
| AXI crossbar 2×4 | 🚧 进行中 |
| SRAM 控制器（64KB，BRAM 推断） | ⏳ |
| AXI→APB 桥 + UART / GPIO | ⏳ |
| 81 阶 FIR 加速器（含 C 驱动） | 🚧 |
| 上板联调（Artix-7，板卡 10/5 到货） | ⏳ |

> 节点：板卡 10/5 到货；技术报告 10/19 前提交；初赛截止 10/20。

## 设计约定（写新模块前先看）

- **位宽 / 端序**：地址与数据均 32bit 小端；WSTRB 为 4bit 字节使能
- **总线**：AXI4，仅 INCR burst、len ≤ 16、不跨 4KB 边界；无 outstanding / exclusive / 乱序
- **ID 路由**：1bit，`0 = CPU（桥）`、`1 = DMA`；从设备回程按 ID 选主
- **存储**：无 DDR；64KB SRAM 用 `reg [31:0] mem[0:16383]` 推断 BRAM（同步读 1 拍），不例化 IP、不用 LUTRAM
- **FIR 集成**：FIR 作为 AXI 从设备挂到 crossbar（0x4000_0000）；滤波完成拉高 `ext_trig`，可触发 DMA（TRIG_SEL = 2）自动搬运

### DMA 寄存器速查（通道 n：base = 0x4000_1000 + 0x100 + n*0x20）

| 偏移 | 名称 | 说明 |
| --- | --- | --- |
| 全局 `+0x000` | VER | 只读，= `0x0001_0006` |
| 全局 `+0x004` | GSTATUS | [5:0] busy、[13:8] done、[21:16] err |
| 通道 `+0x00` | SRC_ADDR | 源地址（4B 对齐） |
| 通道 `+0x04` | DST_ADDR | 目的地址（4B 对齐） |
| 通道 `+0x08` | LEN | 字节数（4 对齐且 ≥ 4） |
| 通道 `+0x0C` | CTRL | [0]start [1]int_en [3:2]burst（0=1 / 1=4 / 2=8 / 3=16 拍） [4][5]src/dst_inc（v1 须为 1） |
| 通道 `+0x10` | STATUS | [0]done(W1C) [1]busy [2]err(W1C) |
| 通道 `+0x14` | NEXT_CH | [3]链式使能 [2:0]链式目标通道 |
| 通道 `+0x18` | TRIG_SEL | 0=软件 1=链式 2=外部事件（ext_trig 上升沿） |

> 完整寄存器手册 + C 驱动示例见本地 `doc/DMA_使用手册与总线对接.md`。

## 代码风格（参照 `src/axi/ahb2axi.v`）

- 注释极简且一律英文（`//read` 这个量级）；行尾不留空格
- 端口 / 信号位宽紧贴变量（`input [31:0]haddr`），不用 `wire` 关键字，不做列对齐
- 运算符两侧单空格；`if (...)` / `case (...)` 关键字后带空格；2 空格缩进

## 注意事项（红线）

- ARM Cortex-M0 RTL（`src/m0-Kernel/`）与 `vendor/` 交付包**不可修改、不可外传**，不进提交物（许可限制）
- 计分模块（互连 / 桥 / DMA / FIR / SRAM 控制器）**必须自研**，禁止挪用 CMSDK 等官方源码
- 提交的代码、文档、视频**不得出现学校 / 队伍 / 指导老师信息**——公开推送前先自查
