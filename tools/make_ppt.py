# -*- coding: utf-8 -*-
"""初赛汇报 PPT 生成脚本（14 页，≤15 页限制）。
用法: python tools/make_ppt.py
产出: doc/报告/初赛汇报PPT.pptx   （可反复运行覆盖；样式可在 PowerPoint/WPS 里再调）
内容: 项目背景 / 架构 / 关键模块(DMA·FIR·互连) / 验证与上板实测 / 性能与资源 / 创新点
"""
import os
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE
from pptx.oxml.ns import qn

FONT = "微软雅黑"
NAVY = RGBColor(0x1F, 0x3B, 0x63)
BLUE = RGBColor(0x2E, 0x74, 0xB5)
ACCENT = RGBColor(0xC0, 0x39, 0x2B)
DARK = RGBColor(0x26, 0x26, 0x26)
GRAY = RGBColor(0x5A, 0x5A, 0x5A)
LIGHT = RGBColor(0xF2, 0xF5, 0xF9)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "doc", "报告", "初赛汇报PPT.pptx")


def _ea(run):
    rPr = run._r.get_or_add_rPr()
    ea = rPr.find(qn("a:ea"))
    if ea is None:
        ea = rPr.makeelement(qn("a:ea"), {})
        rPr.append(ea)
    ea.set("typeface", FONT)


def style_run(run, size=16, bold=False, color=DARK, font=FONT):
    f = run.font
    f.size = Pt(size)
    f.bold = bold
    f.color.rgb = color
    f.name = font
    if font == FONT:
        _ea(run)


def add_text(slide, x, y, w, h, lines, size=16, bold=False, color=DARK,
             align=PP_ALIGN.LEFT, leading=1.0, font=FONT):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    if isinstance(lines, str):
        lines = [(lines, {})]
    first = True
    for item in lines:
        text, opt = item if isinstance(item, tuple) else (item, {})
        p = tf.paragraphs[0] if first else tf.add_paragraph()
        first = False
        p.alignment = opt.get("align", align)
        p.line_spacing = opt.get("leading", leading)
        if opt.get("space_after") is not None:
            p.space_after = Pt(opt["space_after"])
        r = p.add_run()
        r.text = text
        style_run(r, size=opt.get("size", size), bold=opt.get("bold", bold),
                  color=opt.get("color", color), font=opt.get("font", font))
    return tb


def bullets(slide, x, y, w, h, items, size=16, leading=1.12):
    """items: list of (text, level) level=0 bullet，1 子项。"""
    lines = []
    for text, level in items:
        if level == 0:
            lines.append(("• " + text, {"size": size, "bold": False, "space_after": 8}))
        else:
            lines.append(("    – " + text, {"size": size - 3, "color": GRAY, "space_after": 6}))
    return add_text(slide, x, y, w, h, lines, leading=leading)


def content_slide(prs, title, subtitle=None):
    s = prs.slides.add_slide(prs.slide_layouts[6])
    bar = s.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0, prs.slide_width, Inches(0.92))
    bar.fill.solid()
    bar.fill.fore_color.rgb = NAVY
    bar.line.fill.background()
    tf = bar.text_frame
    tf.margin_left = Inches(0.45)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    r = p.add_run()
    r.text = title
    style_run(r, size=22, bold=True, color=WHITE)
    if subtitle:
        p2 = tf.add_paragraph()
        r2 = p2.add_run()
        r2.text = subtitle
        style_run(r2, size=11, color=RGBColor(0xCF, 0xDD, 0xEA))
    return s


def add_table(slide, x, y, w, data, col_w=None, size=12, header=True):
    rows, cols = len(data), len(data[0])
    shp = slide.shapes.add_table(rows, cols, Inches(x), Inches(y),
                                 Inches(w), Inches(0.4 * rows))
    t = shp.table
    if col_w:
        total = float(sum(col_w))
        for i, cw in enumerate(col_w):
            t.columns[i].width = Inches(w * cw / total)
    for ri, row in enumerate(data):
        for ci, val in enumerate(row):
            cell = t.cell(ri, ci)
            cell.margin_left = Inches(0.07)
            cell.margin_right = Inches(0.05)
            cell.margin_top = Inches(0.02)
            cell.margin_bottom = Inches(0.02)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            tf = cell.text_frame
            tf.word_wrap = True
            p = tf.paragraphs[0]
            r = p.add_run()
            r.text = str(val)
            head = header and ri == 0
            style_run(r, size=size, bold=head, color=WHITE if head else DARK)
            cell.fill.solid()
            cell.fill.fore_color.rgb = NAVY if head else (WHITE if ri % 2 else LIGHT)
    return t


def box(slide, x, y, w, h, text, fill=WHITE, line=BLUE, size=12, bold=False,
        color=DARK, shape=MSO_SHAPE.ROUNDED_RECTANGLE):
    b = slide.shapes.add_shape(shape, Inches(x), Inches(y), Inches(w), Inches(h))
    b.fill.solid()
    b.fill.fore_color.rgb = fill
    b.line.color.rgb = line
    b.line.width = Pt(1.0)
    tf = b.text_frame
    tf.word_wrap = True
    tf.margin_left = Inches(0.05)
    tf.margin_right = Inches(0.05)
    tf.margin_top = Inches(0.02)
    tf.margin_bottom = Inches(0.02)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    first = True
    for line in text.split("\n"):
        p = tf.paragraphs[0] if first else tf.add_paragraph()
        first = False
        p.alignment = PP_ALIGN.CENTER
        r = p.add_run()
        r.text = line
        style_run(r, size=size, bold=bold, color=color)
    return b


def arrow(slide, x, y, w=0.4, h=0.26, color=BLUE):
    a = slide.shapes.add_shape(MSO_SHAPE.RIGHT_ARROW, Inches(x), Inches(y),
                               Inches(w), Inches(h))
    a.fill.solid()
    a.fill.fore_color.rgb = color
    a.line.fill.background()
    return a


def note(slide, text):
    slide.notes_slide.notes_text_frame.text = text


def main():
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)

    # ---------------- S1 封面 ----------------
    s = prs.slides.add_slide(prs.slide_layouts[6])
    band = s.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0, prs.slide_width, Inches(2.75))
    band.fill.solid(); band.fill.fore_color.rgb = NAVY; band.line.fill.background()
    add_text(s, 0.8, 0.95, 11.7, 0.9,
             "基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC 设计与实现",
             size=30, bold=True, color=WHITE)
    add_text(s, 0.8, 1.85, 11.7, 0.6,
             "自研 AXI 互连 · 6 通道 DMA · 四核 FIR 加速器 · 64 位数据面（双时钟 70/130 MHz）",
             size=15, color=RGBColor(0xCF, 0xDD, 0xEA))
    add_text(s, 0.8, 3.6, 11.7, 1.6, [
        ("关键结果：FIR 3.37 样本/拍（峰值 4）· DMA 1.02 GB/s · 全链误差 0 LSB · 板级实测通过", {"size": 16, "bold": True, "color": ACCENT, "space_after": 10}),
        ("FPGA：Xilinx Artix-7 XC7A100T", {"size": 13, "color": GRAY}),
    ])
    add_text(s, 0.8, 6.6, 11.7, 0.4, "2026 年 10 月", size=13, color=GRAY)
    note(s, "开场30秒：这是一颗在 XC7A100T 上实现的完整 SoC——CPU 用命题指定的 Cortex-M0，81 阶 FIR 为加速核心；除 M0 核外，AXI 互连、总线桥、DMA、FIR、存储控制器与 UART 全部自研。")

    # ---------------- S2 目录 ----------------
    s = content_slide(prs, "内容概览")
    bullets(s, 1.1, 1.5, 11, 5.2, [
        ("项目背景与需求对照 —— 命题要求逐条响应", 0),
        ("系统架构与关键模块 —— 互连 / DMA / FIR / 数据面演进", 0),
        ("验证体系与上板实测 —— 29 个测试台 + 真机全链路自检", 0),
        ("性能结果、资源占用与架构创新", 0),
    ], size=18)
    note(s, "25秒：汇报分四部分——需求、方案、验证、结果。")

    # ---------------- S3 背景与需求对照 ----------------
    s = content_slide(prs, "项目背景与需求对照")
    add_table(s, 0.6, 1.35, 12.1, [
        ["命题需求", "实现情况"],
        ["CPU：Cortex-M0（指定核，32 位）", "集成于自研总线体系；CPU 域 70 MHz 运行，板级实测通过"],
        ["FIR：81 阶全硬件，误差 < 0.1%，吞吐 ≥ 1 样本/拍", "四核加速器：3.37 样本/拍（峰值 4），全链误差 0 LSB"],
        ["总线：AXI 单拍 + Burst，多主互连、无死锁", "自研 2×4 Crossbar + 双桥，协议专项用例全通过"],
        ["DMA：6 通道独立配置，存储器↔FIR/存储器/UART", "单引擎 + 6 配置集，链式/长笔/外部触发，零差错"],
        ["平台：FPGA 综合实现、主频 ≥ 25 MHz", "xc7a100t 实现收敛；板级 130 MHz 性能档实测全通过"],
    ], col_w=[5.2, 6.9], size=13)
    note(s, "45秒：逐条过需求表。强调三点：FIR 吞吐是要求的 3.4 倍、精度 0 LSB 优于验收线两个数量级、所有总线与 DMA 模块均为自研。")

    # ---------------- S4 系统架构总览 ----------------
    s = content_slide(prs, "系统架构总览", "双时钟域（70 / 130 MHz）· 2×4 Crossbar · 双主共享 64 位从口")
    box(s, 0.55, 1.65, 2.55, 1.35, "Cortex-M0（命题 IP）\n自研 AHB→AXI 桥\n【CPU 域 70 MHz】", size=12)
    arrow(s, 3.18, 2.2)
    box(s, 3.72, 1.65, 2.25, 1.35, "五通道异步 AXI 桥\n格雷码 FIFO + 2FF 同步", fill=LIGHT, size=11.5)
    arrow(s, 6.05, 2.2)
    box(s, 6.58, 1.65, 2.35, 1.35, "2×4 AXI Crossbar\n译码 · 轮询仲裁 · ID 路由\n【数据域 130 MHz】", size=11.5)
    grid = [
        ("SRAM 64 KB\naxi_merge64 双主合并", 1.15),
        ("FIR 四核加速器\n（64 位打包 · 双页乒乓）", 2.35),
        ("DMA 6 通道\n（单引擎 + 6 配置集）", 3.55),
        ("AXI→APB 桥 → UART\n（115200 8N1 演示）", 4.75),
    ]
    for text, gy in grid:
        box(s, 9.35, gy, 3.45, 1.0, text, size=11.5)
        arrow(s, 8.98, gy + 0.38, w=0.33, h=0.22)
    add_text(s, 0.55, 6.2, 12.2, 0.9, [
        ("• 存储：片内 64 KB SRAM（推断式 BRAM）×1 + 指令/数据统一编址", {"size": 12.5, "space_after": 4}),
        ("• 跨域全部经自研异步桥（AFIFO + 2FF 同步 + W 通道门控）；CPU 32 位单拍与 DMA 64 位突发由 axi_merge64 合并接入 64 位从口", {"size": 12.5}),
    ])
    note(s, "60秒：看图讲四层——CPU 子系统、互连层、从设备层、外设层。两个要点：双时钟域解耦（CPU 70M / 数据域 130M），64 位数据面由 axi_merge64 合并 CPU 32 位访问与 DMA 64 位突发。")

    # ---------------- S5 自研互连 ----------------
    s = content_slide(prs, "自研互连：AHB→AXI 桥 + 2×4 Crossbar + AXI→APB")
    bullets(s, 0.8, 1.35, 12.2, 5.6, [
        ("AHB→AXI 桥：M0 单拍访问突发化；读/写 ID 回程路由，支持多个未完成请求", 0),
        ("2×4 Crossbar：双主（CPU 桥 / DMA）× 四从（SRAM / FIR / DMA 寄存器 / APB）", 0),
        ("独立地址译码 + 轮询仲裁：写响应与读数据按 ID 精确回程，无死锁", 1),
        ("AXI→APB 桥：UART 寄存器访问（16 级 FIFO，115200 8N1 演示）", 0),
        ("协议合规：单拍/Burst 全组合专项用例；非法地址默认从口安全响应", 0),
        ("全部互连自研，不依赖第三方 IP", 0),
    ], size=17)
    note(s, "40秒：互连是赛题考核重点。我们做了双桥 + Crossbar 全套自研；强调 ID 回程路由和轮询仲裁两个实现细节，以及协议专项用例。")

    # ---------------- S6 DMA ----------------
    s = content_slide(prs, "DMA 控制器：单引擎 + 6 配置集")
    bullets(s, 0.8, 1.3, 12.2, 5.7, [
        ("6 通道独立配置、同时挂起、轮询排队执行——整模块仅 2051 LUT / 1493 FF", 0),
        ("传输模式：短笔 / 长笔（单笔 ≤256 拍，自动按 4 KB 边界拆分）", 0),
        ("带宽效率 56% → 96.5%：读写全流水（64 深环形队列 + 两级流水）", 1),
        ("硬件链式传输：前序通道完成自动触发下一通道（NEXT_CH）", 0),
        ("外部事件触发：FIR done 上升沿直驱——“搬运 → 计算 → 搬运”全硬件接力", 1),
        ("错误安全：非法参数 / 非 OKAY 响应 → 置错并停止链式", 0),
        ("实测：板上 8 KB 短块 754 MB/s；纯 DMA 峰值 1.02 GB/s（98% 效率）", 0),
    ], size=16.5)
    note(s, "60秒：DMA 是本设计的一块核心。单引擎多配置集省了约六分之五面积；链式与外部触发把 CPU 从数据搬运里彻底解放。板级实测 754 MB/s，仿真纯转移 1.02 GB/s。")

    # ---------------- S7 FIR ----------------
    s = content_slide(prs, "FIR 加速器：对称折叠 + 四相位四引擎")
    bullets(s, 0.8, 1.3, 12.2, 5.7, [
        ("81 阶对称折叠：82 抽头 → 41 唯一系数，每样本乘加减半", 0),
        ("四相位四引擎：164 个乘加/拍（DSP48E1 PCOUT→PCIN 级联链 + 两级汇总树）", 0),
        ("块级实测（N=256）单核 / 双核 / 四核 = 0.83 / 1.41 / 3.37 样本/拍", 1),
        ("峰值 4 样本/拍：每拍消化 1 个 64 位字（4 样本）", 0),
        ("64 位打包 + 双页乒乓：搬运与计算跨块重叠，块间零等待", 0),
        ("全链路误差 0 LSB（逐位一致）；@130 MHz ≈ 438 MSa/s（峰值 520）", 0),
    ], size=16.5)
    note(s, "60秒：重点讲对称折叠把乘加砍半，再用四个相位引擎把吞吐提到 3.37 样本/拍——是赛题要求的 3.4 倍。数据通路 64 位打包，双页乒乓让搬运和计算重叠。")

    # ---------------- S8 数据面演进 ----------------
    s = content_slide(prs, "数据面演进：70 → 双时钟 130 → 64 位")
    add_table(s, 0.7, 1.4, 11.9, [
        ["配置", "带宽", "全链延迟", "关键手段"],
        ["单时钟 70 MHz", "270 MB/s", "10.9 µs（765 拍）", "长笔传输（效率 96.5%）"],
        ["双时钟 70 + 130 MHz", "502 MB/s（1.86×）", "5.9 µs", "自研五通道异步 AXI 桥"],
        ["第二代 64 位数据面", "1020 MB/s（1.99×）", "流式再快 4.1%", "axi_merge64 + 三处 64 位化"],
    ], col_w=[3.4, 2.7, 2.7, 3.1], size=13)
    add_text(s, 0.7, 4.7, 11.9, 2.0, [
        ("• 异步桥：格雷码异步 FIFO + 2FF 同步 + W 通道 AW 门控，两域频率可独立配置", {"size": 13.5, "space_after": 6}),
        ("• 64 位化零侵入：DMA 搬运接口与寄存器语义不变，固件仅缓冲区加 8 字节对齐", {"size": 13.5, "space_after": 6}),
        ("• 板级演示采用 130 MHz 性能档（数据域 130.000 MHz 精确分频）", {"size": 13.5}),
    ])
    note(s, "45秒：展示三步演进。核心是双时钟解耦把数据域推到 130 MHz，再通过 64 位化把每拍事务从 4 字提到 8 字节——带宽翻倍、延迟减半。")

    # ---------------- S9 验证体系 ----------------
    s = content_slide(prs, "验证体系：三层验证 + 29 个测试台")
    bullets(s, 0.8, 1.3, 12.2, 5.7, [
        ("三层验证：单元/模块 → 集成验证（不含 CPU）→ 系统测试（含 CPU 固件）", 0),
        ("29 个测试台覆盖全部模块、子系统与全系统（含纯 DMA 带宽专测、四核全系统直测）", 0),
        ("Python 金标准“三方对拍”：RTL 仿真 / C 固件自检 / Python 模型任意两方可独立比对", 0),
        ("核级裁决 TB：同一向量绕过系统直接灌注 FIR 核，快速二分定位边界问题", 0),
        ("关键结果：64/128/256 块长误差 0 LSB；STREAM 乒乓 A/B 逐位一致", 0),
        ("综合与实现 0 错误 0 关键警告；问题均在仿真与综合阶段解决", 0),
    ], size=16.5)
    note(s, "40秒：验证方法论。三层验证是按赛题定义组织的；重点是三方对拍——任何两方都能互相独立证明，数值验证变成可复现的确定性过程。")

    # ---------------- S10 上板实测（一） ----------------
    s = content_slide(prs, "上板实测（一）：全链路自检一次通过", "QMTECH 悟空核心板（XC7A100T）· 115200 8N1 · 烧录后一次上电全量输出")
    add_text(s, 0.85, 1.45, 5.3, 4.6, [
        ("Hello", {}), ("FIR N=64  err=0", {}), ("FIR N=128 err=0", {}),
        ("FIR N=256 err=0", {}), ("FIR DEMO PASS", {}),
        ("STREAM cyc=3973 perblk=993", {}), ("STREAM err=0", {}), ("STREAM PASS", {}),
    ], size=15, font="Consolas", color=RGBColor(0x00, 0x60, 0x30), leading=1.35)
    add_text(s, 6.6, 1.55, 6.1, 4.6, [
        ("全链路自检（CPU → AXI → DMA → FIR → 回读 → 比对）", {"size": 15, "bold": True, "space_after": 10}),
        ("• 三种块长 64/128/256 误差全部为 0 LSB（逐位一致）", {"size": 13.5, "space_after": 8}),
        ("• 流式乒乓 A/B 双跑逐位自证 STREAM PASS", {"size": 13.5, "space_after": 8}),
        ("• 板级资源：LUT 11431 / FF 7031 / BRAM 16 / DSP 167", {"size": 13.5, "space_after": 8}),
        ("• 130 MHz 性能档：全功能实测通过（含故障注入自检演示）", {"size": 13.5}),
        ("", {"size": 6}),
        ("（此处可插入板卡照片 / 串口实测截图）", {"size": 12, "color": GRAY}),
    ])
    note(s, "60秒：对应视频里的上电段落——串口滚出 8 行自检，三种块长全 0 误差，流式自证 PASS。这一段是全系统功能的直接证据。")

    # ---------------- S11 上板实测（二） ----------------
    s = content_slide(prs, "上板实测（二）：性能报告 + 故障注入自证")
    add_text(s, 0.85, 1.4, 5.6, 4.8, [
        ("p  → 板载性能报告（SysTick 硬件计数）", {"size": 14.5, "bold": True, "space_after": 8}),
        ("DMA 8KB SRAM→SRAM：760 拍 / 754 MB/s", {"size": 13.5, "space_after": 4}),
        ("FIR N=256 端到端：含 CPU 调度口径", {"size": 13.5, "space_after": 4}),
        ("", {"size": 8}),
        ("e  → 故障注入自检", {"size": 14.5, "bold": True, "space_after": 8}),
        ("RUN1 正常：err = 0", {"size": 13.5, "space_after": 4}),
        ("RUN2 故意改坏系数：err = 5077", {"size": 13.5, "space_after": 4}),
        ("RUN3 恢复：err = 0", {"size": 13.5}),
    ])
    add_text(s, 6.9, 1.6, 5.8, 4.6, [
        ("为什么故障注入重要？", {"size": 15, "bold": True, "color": ACCENT, "space_after": 10}),
        ("• 自检不是打印字符串：把系数改坏，误差立刻跳变——证明比对真的发生在硬件计算路径上", {"size": 13.5, "space_after": 10}),
        ("• 两轮对照 + 恢复，任何“写死 PASS”都过不去", {"size": 13.5, "space_after": 10}),
        ("• 演示时现场可复现：串口敲一个键即可", {"size": 13.5}),
    ])
    note(s, "60秒：视频演示重点。p 命令给实时性能数字（每个数来自 SysTick 硬件计数器）；e 命令现场证明自检真实性——改坏系数 err 立刻跳到 5077，恢复后归零。")

    # ---------------- S12 性能汇总 ----------------
    s = content_slide(prs, "性能指标汇总")
    add_table(s, 0.7, 1.35, 11.9, [
        ["指标", "结果", "说明"],
        ["FIR 吞吐", "3.37 样本/拍（峰值 4）", "@130 MHz ≈ 438 MSa/s；要求 ≥1，为要求 3.4 倍"],
        ["DMA 带宽", "1.02 GB/s", "仿真纯转移 98% 效率；板上 8 KB 实测 754 MB/s"],
        ["主频", "CPU 70 MHz + 数据域 130 MHz", "板级实测运行；UART 115200 波特率自证时钟"],
        ["系统延迟", "5.9 µs", "全链 765 拍（256 点长笔块）；单时钟口径 10.9 µs"],
    ], col_w=[2.7, 4.2, 5.0], size=13)
    add_text(s, 0.7, 5.6, 11.9, 1.2, [
        ("• 测量口径全部可复现：板级数字来自片内 SysTick 硬件计数器，仿真数字来自逐拍金标准", {"size": 13}),
    ])
    note(s, "45秒：四项决赛指标一页过。强调数字来源：板上是硬件计数器实测，仿真是逐拍对齐——两套数字互相印证。")

    # ---------------- S13 资源与创新 ----------------
    s = content_slide(prs, "资源占用与架构创新")
    add_table(s, 0.7, 1.35, 6.0, [
        ["资源", "占用"],
        ["LUT", "11431（18.03%）"],
        ["FF", "7031（5.54%）"],
        ["BRAM", "16（11.85%）"],
        ["DSP48E1", "167（69.58%）"],
    ], col_w=[2.4, 3.6], size=13)
    add_text(s, 7.1, 1.3, 5.7, 5.5, [
        ("架构创新点", {"size": 16, "bold": True, "space_after": 10}),
        ("① 硬件链式 DMA：通道完成自动接力，无需 CPU 干预", {"size": 13.5, "space_after": 8}),
        ("② 单引擎 + 6 配置集：面积约为六引擎方案的 1/6", {"size": 13.5, "space_after": 8}),
        ("③ 对称折叠 + 四相位四引擎：峰值 4 样本/拍", {"size": 13.5, "space_after": 8}),
        ("④ 五通道异步 AXI 桥：CPU/数据域解耦，130 MHz 极限收敛", {"size": 13.5, "space_after": 8}),
        ("⑤ axi_merge64：32 位 CPU 与 64 位 DMA 双主合并接入，零侵入升级", {"size": 13.5}),
    ])
    note(s, "40秒：资源一页 + 五个创新点。重点讲②为什么小（配置集共享引擎）和⑤怎么做到升级零改动（合并器在从口侧消化差异）。")

    # ---------------- S14 总结 ----------------
    s = content_slide(prs, "总结")
    add_text(s, 0.9, 1.6, 11.6, 1.4, [
        ("一条完整自研链路：从 RTL、验证、驱动到板级实测全部打通", {"size": 20, "bold": True, "color": NAVY, "space_after": 6}),
        ("功能正确（0 LSB）· 性能达标（3.4 倍余量）· 资源可控 · 实机验证", {"size": 15, "color": GRAY}),
    ])
    band = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(0.9), Inches(3.6),
                              Inches(11.6), Inches(1.25))
    band.fill.solid(); band.fill.fore_color.rgb = NAVY; band.line.fill.background()
    tf = band.text_frame; tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]; p.alignment = PP_ALIGN.CENTER
    r = p.add_run(); r.text = "3.37 样本/拍    ·    1.02 GB/s    ·    130 MHz    ·    5.9 µs    ·    0 LSB"
    style_run(r, size=19, bold=True, color=WHITE)
    note(s, "20秒收尾：一句话——完整、自研、实测通过。五个关键数字收束。接答疑。")

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    prs.save(OUT)
    print("saved:", OUT, "| slides:", len(prs.slides.__iter__.__self__._sldIdLst))


if __name__ == "__main__":
    main()
