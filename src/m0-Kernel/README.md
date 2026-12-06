# Cortex-M0 授权源码放置说明

完整 SoC 使用 Arm Cortex-M0 DesignStart Eval（AT511 r2p0）。本目录仅提交说明文件，不再分发授权 CPU RTL。

请通过 Arm 官方渠道取得适用的授权交付包，按其许可使用，并将以下文件放入本目录：

- `CORTEXM0INTEGRATION.v`
- `cortexm0ds_logic.v`

文件来自交付包的 `cores/cortexm0_designstart_r2p0/logical/` 目录。独立 FIR 等不实例化 CPU 的模块级 testbench 无需这些文件。
