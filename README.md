# ICT四邮四电比赛

## 文件夹结构

```
src/
  m0-Kernel/   cortexm0ds_logic.v	CORTEXM0INTEGRATION.v
docs/           README.md/	赛题/
```

## 简介

本仓库为南京邮电大学打工皇帝队制作ICT赛题三的代码仓库。系统通过M0软核的AHB-Lite Master，经过AHB-AXI总线桥、AXI-APB总线桥，下挂SRAM，DMA*6， FIR运算单元， UART等外设。实现赛题。

## 地址映射

| 区间                           | 大小 | 设备                                      |
| ------------------------------ | ---- | ----------------------------------------- |
| `0x0000_0000 – 0x0000_FFFF` | 64KB | SRAM（Code 区，复位向量表在 0x0）         |
| `0x4000_0000 – 0x4000_0FFF` | 4KB  | FIR 寄存器 + 系数/数据缓冲窗口            |
| `0x4000_1000 – 0x4000_1FFF` | 4KB  | DMA 全局 + 6 通道寄存器                   |
| `0x4001_0000 – 0x4001_FFFF` | 64KB | APB 区：UART`+0x0000`、GPIO `+0x1000` |
