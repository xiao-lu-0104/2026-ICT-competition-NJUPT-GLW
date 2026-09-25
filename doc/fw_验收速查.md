# 固件验收速查卡（W1）

> 目的：每次改完四件套，**1 分钟**确认"镜像仍然是好的"。
> 用法：在 `e:\ICT\src\firmware` 下打开 PowerShell，按下表逐条跑。

## 0. 构建（零警告才算过）

```powershell
arm-none-eabi-gcc -mcpu=cortex-m0 -mthumb -Os -Wall -Wextra -ffreestanding -nostdlib -nostartfiles -T link.ld startup.s main.c -o fw.elf
arm-none-eabi-objcopy -O binary fw.elf fw.bin
python bin2mem.py fw.bin fw.mem
```

## 1. 验收三连

| # | 命令 | 合格线（对着看一眼） |
|---|---|---|
| 1 | `arm-none-eabi-objdump -d fw.elf \| Select-Object -First 12` | `0x00: .word 0x00010000`；`0x04: .word 0x00000009`；`0x08: bl main` |
| 2 | `Get-Content fw.mem \| Select-Object -First 4` | `00010000` / `00000009` / `f802f000` / `0000e7fe` |
| 3 | `arm-none-eabi-size fw.elf` | text = 50；mem 行数 = ⌈text/4⌉ = 13 行 |

> 3 条全过 = 验收通过，可以去写 TB 了。

## 2. 为什么是这三个数（30 秒理解）

- **第 1 个字 = 初始 MSP** = 栈顶（0x10000 = 64K SRAM 顶部，8 字节对齐）；
- **第 2 个字 = Reset 向量** = `Reset_Handler(0x8) | 1`，**bit0=1 表示 Thumb**（给偶数就锁死）；
- **mem 每行 = bin 的 4 字节小端合并**（TB 内存模型 `reg [31:0] mem[]` + `$readmemh` 的契约）。

## 3. 不合格时对照

| 症状 | 病因 |
|---|---|
| `Reset_Handler` 不是 0x8 | 向量表没排最前 / link.ld 顺序被改 |
| 第 2 个字是偶数 | startup.s 缺 `.thumb_func` |
| 第 1 个字不是 0x10000 | `_estack` 或 MEMORY 定义改了 |
| mem 前两行和 bin 对不上 | bin2mem.py 字节序被改 |
| 编译 `undefined reference` | 少了 `-nostdlib`，或循环被优化成 memcpy |

## 4. 常见"改程序后注意"

- 程序变大 → `Reset_Handler` 地址可能变（向量表项数变了），**先看 bit0 是否为 1**，再核对具体值；
- 改了编译选项（-O 等级）→ 反汇编会变，属正常；
- 只要"栈顶值合法 + Reset 向量为奇数 + mem 行数与大小匹配"三条不变，镜像就是好的。

## 5. 现在不用做的（等触发条件再做）

| 事项 | 什么时候做 |
|---|---|
| 补 HardFault 向量（2 行） | 建议现在顺手补（W2 调 DMA 时能救命），不做也不阻塞 |
| .bss 清零 | 第一次用全局/静态变量时 |
| 构建脚本（ps1/Makefile） | 三条命令敲烦了的时候 |
| .data 拷贝 | 永远不用（当前"全镜像直接加载"设计） |
