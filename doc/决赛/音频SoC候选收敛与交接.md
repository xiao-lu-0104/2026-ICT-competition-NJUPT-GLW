# 音频 SoC 候选收敛与交接

最新安排（L077，2026-11-24）：用户确认11月26日以L054纯串口展示，音频只在报告/PPT中列扩展计划与已完成准备；等模拟转接线到货后再做采集/出声/FIR听测。音频V7已完成离线签核及首次板上数字检查，启动TX欠载4、三段稳态增量0，但模拟未验收。当前已停止音频并JTAG恢复L054，启动/p/k/b/e均通过，COM12已释放，SPI Flash未写。原V7数字测试证据保留logs/board_audio_1124_v2，恢复证据logs/board_audio_1124_restore_l054。


更新：2026-11-23。评分镜像仍为 L054；用户已恢复板卡连接，L054单次复连验收通过；音频模块正在按丝印准备接线，音频候选尚未下载。新安排为11月26日交材料，优化与演示可继续至12月3日；视频可纯串口。

## 候选范围

音频候选独立顶层 `src/audio/soc_board_audio.v`，CPU 71.724138MHz、数据域130MHz。CPU块处理与连续音频独占同一套四路FIR，不复制164个FIR DSP。该候选关闭自动分块调度器（P_SCHED_EN=0），不能直接替代含调度器的评分镜像。

`tools/make_audio_variants.py` 从既有模块生成独立音频版本，包含 FIR 所有权、CSR、串口控制和 I²S 主时钟接口；不修改 L054 冻结的37个硬件输入。`python tools/check_release_artifacts.py` 仍通过。

| 控制 | 行为 |
|---|---|
| `d` | 连续旁路；每点仍经过FIR，维持滤波历史 |
| `a` | 连续FIR；已运行时仅切换输出选择，不重载系数 |
| `q` | 通过握手冻结计数，再读状态、输入/输出点数、过载/欠载原始累计值 |
| `x` | 停止音频，丢弃不满四点组，复位FIR历史；下次CPU计算重新装系数 |
| `p/e/w/k` | 先退出音频，再执行原有命令；退出超时则不进入基准 |

音频启用请求等待已有CPU块提交；等待/运行期间拒绝新的CPU START和系数写入。CSR为FIR基址0x40000000加0x200控制、0x204状态、0x208/20c过载/欠载、0x210快照请求、0x214/218输入/输出点数、0x21c版本。

生产固件 `logs/firmware_audio_1123_v2/fw.bin` 为8856B，含500ms启动稳定等待，未启用 SimPrintOnly 或 AudioSelfTest；仿真固件单独保存，不混作板测程序。`audio_selftest` 验证退出音频后的CPU块结果；完整UART用例另验证真实串行 d/a/q/x 及退出后的 p。

## 时钟与采样

FPGA提供 MCLK≈12.2881356MHz、BCLK≈3.07203390MHz、采样率≈48000.5297Hz。PCM1808使用slave、I²S，MD1/MD0/FMT均低；PCM5102A使用三线PLL。详细接线见[引脚核对](音频V1引脚与时钟核对.md)，实物方向与焊桥还需确认。

内部I²S状态、计数器、两个FIFO音频侧均用MCLK；ADC数据经两级同步，在BCLK上升后一个MCLK的使能点取值。DAC数据和LRCK都由实际BCLK下降沿寄存器输出，避免先前使能写输出导致的外部hold修补长路由。ADC最长45ns外部延迟和最短延迟已纳入串行链路仿真；物理签核还需验证端口到同步器、转发时钟延迟及采样余量。

## 离线证据与失败记录

| 运行目录（logs下） | 结果及限制 |
|---|---|
| `wide_regression/audio_ownership_1123_v1` | 快照和FIR所有权仿真通过，覆盖忙时启用、拒绝写入、旁路切换、中断部分组、恢复CPU |
| `wide_regression/audio_audio_output_fix_1123_v2` | 真实MMCM/ODDR、I²S、FIFO、连接层和FIR链路通过；两轮共256点、16368个串行位，启动后无新增xrun |
| `wide_regression/perf_audio_full_uart_1123_v1` | 较早V3源码完整CPU/UART仿真：启动三种N、STREAM、d/a/q/x已通过，退出后8KB性能四档和FIR检验仍运行；不能当作V4最终通过 |
| `audio_soc_build_master130_v1` | setup −25.937ns/2条失败，DAC/LRCK IO问题；CPU/数据域本身通过，禁止发布 |
| `audio_soc_build_master130_v2` | IO问题已修复，DMA setup −0.586ns/109条失败，禁止发布 |
| `audio_soc_build_master130_v3` | setup −0.270ns/45条失败，hold +0.036ns、pulse +2.716ns；主要DMA突发计算路径，禁止发布 |
| `audio_soc_work_1123/payload_v1_latency_method_check` | 仅审计方法原型：7个FIFO载荷、64位快照物理预算通过；V1整体时序失败，不能作为最终签核 |

V1/V2/V3变更前源码分别保存在 `logs/audio_soc_work_1123/v1_source_before_output_fix`、`v2_source_before_reset_fix`、`v3_source_before_cdc_fix`，各轮构建有输入SHA。失败候选均未生成或下载位流。

V4修正两项CDC结构：音频模式复位寄存器由已同步的数据域复位释放；跨域ready在本地同步复位后启动。同时生成 `uart_audio.v`：起始位边沿改为同步器第二级与其历史值比较，第一级只驱动第二级。原UART第一级参与边沿检测的问题仅在音频候选修复，L054冻结源保持原样；既有P02验收范围不应扩写成全部外设CDC已关闭。V4完整命令仿真、UART 769字节测试及串行链路通过；最终setup仍−0.212ns/23失败，一次限定clock优化未改善。7FIFO/64位快照/ADC耦合余量22.643ns及64KB INIT已核验，DRC Error0但PLCK-23输入时钟布线警告保留，未生成位流。详见L068。

V5现用独立dma6_audio.v，改为按拍数计算4KB边界；362624组合恒等检查、64/128/背压DMA三例及CPU控制回归PASS，全量实现和完整命令仿真已启动。V5含20pF短线负载假设，生产FW仍8856B。V4修改前源归档v4_source_before_dma_fix；后续AI先核对各轮source_manifest，不把旧通过记录当成V5完整签核。

V6另修复启用请求刚置位时的一拍系数AW保护窗口，busy/request/session共同拒绝写入；新增背靠背测试先在旧V5复现错误resp=0，再在V6通过。V5因此即使时序通过也禁止发布。V6全量实现和整机仿真正在运行，修改前源存v5_source_before_owner_guard，详见L069。

V7写预填充门槛改写已通过10956160组实际RTL函数对照、宽DMA三例、CPU控制及完整UART命令回归；最终setup +0.010ns、hold +0.045ns、pulse +2.716ns，失败0。现正在对V7最终实现重做完整只读审计，尚未生成或下载音频位流。

独立离线候选已生成：`logs/audio_release_master130_v7/soc_board_audio.bit`，SHA256 `89c7ac2419f2ea28a0db831331331727ab4ca485769c391e097b547b189f6123`。固件8856B已嵌入位流，不需另行下载程序；候选关闭scheduler，不替换评分L054。候选目录含签核/源manifest、主要报告及normal_L054_rollback.bit，16个快照文件另加artifact_manifest；不包含完整源码/许可CPU。尚未下载或实物验收。

最终审计目录为audio_soc_work_1123/v7_raw_audit和v7_payload_audit；7FIFO、64位快照、14组Gray、64KB INIT、ADC余量21.619ns、UART同步器和DRC检查通过，2324条CDC完成协议分类但保留Critical原始条目，无waiver。全局setup仅+0.010ns，额外+0.1ns目标未达。用户实物数字接口已逐针整理，DAC四组未焊可以侧排针固定电平，不必先焊桥。实际5V来源/电压与JP2针1方向还在核实，当前模块保持断电。

下一步是实物接线核对→候选启动/CPU命令→旁路d/FIR a及q稳态xrun→退出x后p/k/e/w→低音量1k/12k/混合音比较；最后恢复评分L054。数字控制通过与模拟链路出声分开记录，任何一项未做不能勾P14总项。

只读审计入口为audit_audio_soc.tcl与audit_audio_payload.tcl，后处理review_audio_cdc.py、check_audio_init.py、check_audio_payload.py；check_audio_signoff.py已在V7实际运行PASS，emit_audio_candidate.tcl在重新核对所有证据SHA后仅生成本地位流。见baseline L071，未连接硬件执行音频测试。

## 已备演示素材

`python tools/make_audio_demo_assets.py` 生成 `logs/audio_demo_assets_1123`：48kHz、16位双声道、各5秒的1kHz、12kHz和两者混合原始测试音，带10ms淡入淡出，manifest记录SHA。上板后先低音量播放1kHz，比较 d/a，再用混合音配合采集频谱展示滤波效果。12kHz是名义采样率下的数学零点，不能把浮点数值残差写成实际模拟衰减。

82抽头线性相位FIR的40.5点群延迟约0.844ms；分组缓冲、ADC/DAC还增加延迟，不能与评分N256 CPU窗口约7.22μs混用。启动可能产生4点欠载，q保留原始累计值，实物验收关注稳定后计数是否继续增长；该4点数值来自当前仿真，不预先承诺所有实物情况相同。
