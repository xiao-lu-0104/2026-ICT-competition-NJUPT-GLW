# P09 CPU提频评估

日期：2026-11-19。交付基线仍L044，四路FIR/128位/130MHz数据域保持。最新结论见L054：71.724138MHz局部clock/INIT ECO已完整上板验收并作为当前版本；72.222MHz全量实现未通过。以下过程记录保留。

## 依据

读取L044最终impl.dcp，CPU关键路径为指定CPU核内部17级组合逻辑，数据延迟13.526ns（逻辑2.358、布线11.168，约82.6%为布线），CPU WNS +0.324ns。CPU核RTL不改，优先通过时钟配置和实现优化尝试小幅提频。

VCO仍1300MHz，CLKOUT1除10仍130MHz，仅调整CLKOUT0：

| 除数 | 精确名义CPU频率 | 现有布线CPU setup | 现有布线CPU hold |
|---|---:|---:|---:|
| 18.5 | 70.270270MHz | +0.324ns | +0.036ns |
| 18.125 | 71.724138MHz | +0.035ns | +0.036ns |
| 18 | 72.222222MHz | −0.061ns | +0.036ns |
| 17.5 | 74.285714MHz | −0.445ns | +0.036ns |

数据来自logs/p09_cpu_review。表中MHz按1300/除数算，TSV内按Vivado三位小数period倒算的MHz会略有舍入误差。该检查只在私有分析会话改变MMCM参数并报告，不写DCP/bit、不下载。直接改72.222MHz未通过，不能称可以交付。先实现72.222MHz候选，目标增幅2.78%；实现或板测不通过则拒绝合入。71.724MHz保留为备选，不因其只读setup正值就跳过完整验收。

## 实现

板级P_CPU_DIVIDE新增参数，0保留每种时钟模块原有默认：130MHz变体为18.5，126MHz旧变体为9；指定CPU核不改。两个时钟模块同名不同文件，避免修改接口破坏旧构建。板顶参数默认0，普通构建仍70.270270MHz。

build_board_wide第9个参数可选CPU除数，限定16.25..20且步进0.125，0使用默认。非默认必须携带固件build.json，cpu_hz需与1300000000/除数四舍五入的整数Hz一致。negative.tcl验证错误频率与非法小数均拒绝。固件仍从CpuHz生成计时常数，UART依赖数据域频率所以不随CPU改。

候选固件logs/firmware_p09_cpu72，9168B，参数-SchedDemo -PrintBase 12288 -CpuHz 72222222。候选实现logs/board128_build_p09_cpu72，独立工作目录logs/p09_cpu72_work，命令：

```powershell
./tools/build_firmware.ps1 -OutDir logs/firmware_p09_cpu72 -SchedDemo -PrintBase 12288 -CpuHz 72222222
# 在logs/p09_cpu72_work下执行
vivado -mode batch -source ../../tools/build_board_wide.tcl -tclargs 128 impl p09_cpu72 logs/firmware_p09_cpu72/fw128.mem 4 1 default none 18.0
```

新MMCM模型检查默认与72.222MHz的实际CPU周期、130MHz数据周期、复位/短脉冲恢复。完整实现后仍需setup/hold/PW、BRAM零异步来源、Gray、FIFO载荷物理预算、CDC归类、固件INIT和源码指纹审计，再重复上板p/k/b/e/w/AUZ。CPU MHz提高不保证整链吞吐同比提高，各窗口分别报告。最新验收状态见baseline后续日志。

当前模型结果：system_p09_clocks两例ALL PASS，默认CPU14.231ns、候选13.846ns，数据均7.692ns；非法divider18.03与72MHz硬件/70MHz固件组合的拒绝测试均PASS。完整物理实现仍待结果，未生成正式新成绩。

## P10备选的数学可行性（尚未实现）

候选公式先取有符号floor商q=x>>>SHIFT，余数r=x mod 2^SHIFT；若r大于half或等于half且q奇数，则q+1，再有符号饱和。这与现有abs→舍入→恢复符号的ties-to-even数学结果一致，有机会去掉全宽绝对值加法和输出恢复符号电路。

只读数学探索181690例通过，以Fraction精确有理数round为独立参考，覆盖小位宽穷举、48位随机、负数/半LSB/饱和边界。证据logs/p09_cpu_review/rounding_feasibility.json。尚未写RTL、未综合，所以不能认定面积下降或位级实现已验证。若后续实现，48位/shift15的商为33位，正向进位需扩成34位，必须明确signed扩展和加法位宽；shift=1须避免空切片。只评估当前0<SHIFT<IN分支，其他既有参数分支不顺带改语义。P10仍未勾选，本轮先看P09结果。

实现策略对照：原ExtraTimingOpt布局长时间停留在布局后优化，主动中断，保留synth.dcp与NOT_RELEASED记录；未当作时序失败。相同新综合网表另用Explore布局并完整重新opt/place/route，产物board128_build_p09_cpu72_explore，脚本explore.tcl、日志explore_console.log。源码及固件不变，最终结果待验收。

### 独立模块综合与RTL探针结果

logs/p10_round_probe仅在logs内新增实际48→16/Q15候选，不修改src/fir。RTL比较337707组（所有输出量化区间附近的半LSB/饱和边界、极值及随机）全部一致。四路独立输入、无IO缓冲的OOC综合：旧实现656 LUT，新实现76 LUT，FF/DSP均0；模块LUT减少580（88.4%）。这不是整机资源测量，不能直接在12924上减580；实际SoC集成的优化共享、时序、寄存保持及各参数兼容仍需验收。脚本、报告和哈希见该目录summary.json。P10仍未实现进主线，不勾选。

## 保守71.724MHz备选（L052）

局部clock/INIT ECO从L044最终DCP派生，非全量新综合。只改实际MMCM CPU除数18.125与匹配的9168B固件INIT，重新路由、STA/DRC/Gray/CDC/FIFO预算签核。参数源差异可逆到L044原始文件SHA，规范化网表除显式允许的时钟值和RAM初值外完全一致。最终资源与L044相同，WNS/WHS/WPWS +0.035/+0.036/+2.716ns、失败0；内部0.1ns未达。bit SHA cd493933d9f374a2bffe151ba2759d53fdd44435b01c832f83f35a42d25ce1b5。静态通过不等于上板通过：COM12准备测试时已断开，未下载，等待重新连接。

71.724MHz正常及独立延迟两种候选均已生成并通过静态/INIT/网表核对，详情L053。当前CP210x断开，尚未上板。正常候选cd493933...ce1b5，延迟候选f13f2d94...a2dae；两者保持130MHz数据域和原资源，名义CPU增幅2.07%不算已验收性能收益。

## L054最终取舍

71.724138MHz正常候选完成10次重新配置启动、19次A/B、10组p及全部演示，独立N256另10次启动/20块误差0，之后恢复并复检正常镜像。P09按此档位完成，CPU名义频率+2.07%、资源不变。当前正常bit cd493933...ce1b5，固件9168B，详见baseline L054。局部ECO并未重新综合CPU核或修改其RTL；完整源差异、网表等价、路由/时序/CDC/INIT审计留档。

按新时基换算，CPU调度51.280μs、硬件调度7.682μs；DMA引擎仍2016.97MB/s，软件LONG约1189.40MB/s；重触发约187.99MSa/s，含检查E2E约333.97kSa/s。独立N256 CPU窗口两种系数状态中位均7.222μs。主要确定收益为主频，其他小幅波动不夸大为硬件吞吐提升，无功耗下降证据。

72.222MHz Explore最终WNS−0.110ns、36个setup失败，WHS+0.056ns、WPWS+2.716ns。12903 LUT/8772 FF/18 RAMB36/167 DSP，未产生交付位流。最差路径是130MHz数据域DMA的e_rb→rnext_b同步复位控制；这是此实现策略的整体时序失败，不证明CPU核心不能运行72.222MHz。原ExtraTimingOpt中断与Explore失败分开记录，不继续本轮策略扫频。

当前WNS+0.035ns虽过硬性要求，内部0.1ns目标尚未达到。P10 OOC面积探针仍不等于整机成果，作为下一项独立优化验证；旧L044位流保留回退。
