# -*- coding: utf-8 -*-
"""生成 14 页初赛技术汇报；图表、框图与文字均可编辑。"""
from pathlib import Path
import json
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE, MSO_CONNECTOR
from pptx.chart.data import CategoryChartData
from pptx.enum.chart import XL_CHART_TYPE, XL_LABEL_POSITION, XL_TICK_MARK, XL_LEGEND_POSITION
from pptx.oxml.xmlchemy import OxmlElement

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'doc' / '报告' / '初赛技术汇报_14页.pptx'
NAVY, WHITE, LIGHT, RED = ['1F3B63', 'FFFFFF', 'F2F5F9', 'C0392B']
DARK, GRAY, BORDER, GREEN = ['26354A', '617087', 'D5DDE7', '96E6B0']
FONT = '微软雅黑'
prs = Presentation()
prs.slide_width, prs.slide_height = Inches(13.333333), Inches(7.5)
prs.core_properties.title = '基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC 设计与实现'
prs.core_properties.subject = '赛题三 · 初赛汇报 · 8 分钟'
prs.core_properties.author = ''
prs.core_properties.last_modified_by = ''
TIMES = [20,15,30,50,35,45,45,35,35,40,50,30,30,20]
NOTES = [
 '除命题指定的处理器核外，关键模块全部自研，并已完成实机全链路验证。',
 '汇报依次说明需求、架构、验证和结果，重点展示自主设计与实机证据。',
 '逐条响应命题要求，突出吞吐达标、全链误差零和自研总线体系。',
 '处理器与数据域由异步桥连接，双主共享数据面，搬运和计算形成闭环。',
 '互连通过独立译码、轮询仲裁和标识回程，保障双主访问有序完成。',
 '六通道共享一个引擎，链式和外部触发实现搬运、计算、搬运硬件接力。',
 '3.37 样本/拍 = 命题要求的 3.4 倍；对称折叠与四引擎提升吞吐。',
 '数据面依次经历提频、跨域和拓宽，带宽提升同时保持寄存器语义不变。',
 '三层验证与三方对拍互相印证，全链误差 0 LSB，结果可独立复现。',
 '串口展示三种块长零误差与流式通过，130 MHz 板级全功能通过。',
 '性能数字来自硬件计数器；改坏系数后误差跳变，恢复归零证明自检有效。',
 '区分核吞吐、仿真带宽与板级实测，四项指标数字都有明确来源。',
 '资源占用可控，五项架构创新共同支撑高吞吐与完整自研链路。',
 '从设计、验证到驱动和实机全部打通，以五个关键数字结束汇报。',
]

def rgb(v): return RGBColor.from_string(v)

def rect(s,x,y,w,h,fill=LIGHT,line=None):
    z=s.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    z.fill.solid(); z.fill.fore_color.rgb=rgb(fill)
    z._element.spPr.append(OxmlElement('a:effectLst'))
    if line: z.line.color.rgb=rgb(line); z.line.width=Pt(1)
    else: z.line.fill.background()
    return z

def txt(s,x,y,w,h,text,size=18,bold=False,color=DARK,align=PP_ALIGN.LEFT,font=FONT):
    z=s.shapes.add_textbox(Inches(x),Inches(y),Inches(w),Inches(h))
    tf=z.text_frame; tf.word_wrap=True
    tf.margin_left=tf.margin_right=0
    tf.margin_top=tf.margin_bottom=0
    for i,line in enumerate(text.split('\n')):
        p=tf.paragraphs[0] if i==0 else tf.add_paragraph()
        p.alignment=align; p.line_spacing=1.15; p.space_after=Pt(3)
        r=p.add_run(); r.text=line; r.font.name=font; r.font.size=Pt(size)
        r.font.bold=bold; r.font.color.rgb=rgb(color)
        ea=OxmlElement('a:ea'); ea.set('typeface',FONT); r._r.get_or_add_rPr().append(ea)
    return z

def wire(s,x1,y1,x2,y2,arrow=False,color=NAVY,width=1.7):
    z=s.shapes.add_connector(MSO_CONNECTOR.STRAIGHT, Inches(x1), Inches(y1), Inches(x2), Inches(y2))
    z.line.color.rgb=rgb(color); z.line.width=Pt(width)
    if arrow:
        end=OxmlElement('a:tailEnd'); end.set('type','triangle'); end.set('w','sm'); end.set('len','sm')
        z._element.spPr.find('{http://schemas.openxmlformats.org/drawingml/2006/main}ln').append(end)
    return z

def box(s,x,y,w,h,title,detail='',dark=False,size=18):
    rect(s,x,y,w,h,NAVY if dark else WHITE,None if dark else BORDER)
    th=.42 if detail else h-.16
    txt(s,x+.13,y+.16,w-.26,th,title,size,True,WHITE if dark else NAVY,PP_ALIGN.CENTER)
    if detail: txt(s,x+.13,y+.68,w-.26,h-.72,detail,13,False,WHITE if dark else GRAY,PP_ALIGN.CENTER)

def bullet_rows(s,items,x=.62,y=1.45,w=7.1,step=.78,size=17):
    for i,item in enumerate(items):
        rect(s,x,y+i*step+.09,.055,.28,NAVY)
        txt(s,x+.2,y+i*step,w-.2,step-.12,item,size)

def callout(s,text,y=6.13,size=18):
    rect(s,.6,y,12.13,.56,LIGHT)
    txt(s,.8,y+.13,11.73,.36,text,size,True,NAVY)

def slide(title,sub):
    s=prs.slides.add_slide(prs.slide_layouts[6])
    rect(s,0,0,13.333333,.97,NAVY)
    txt(s,.6,.16,12.15,.4,title,25,True,WHITE)
    txt(s,.62,.64,12,.24,sub,10.5,False,'DAE3EF')
    return s

def table(s,x,y,w,rows,widths,heights,size=17,result_col=None):
    sh=s.shapes.add_table(len(rows),len(rows[0]),Inches(x),Inches(y),Inches(w),Inches(sum(heights)))
    t=sh.table
    for j,v in enumerate(widths): t.columns[j].width=Inches(w*v/sum(widths))
    for i,row in enumerate(rows):
        t.rows[i].height=Inches(heights[i])
        for j,value in enumerate(row):
            c=t.cell(i,j); c.fill.solid(); c.fill.fore_color.rgb=rgb(NAVY if i==0 else (LIGHT if i%2 else WHITE))
            c.margin_left=Inches(.17); c.margin_right=Inches(.14)
            c.margin_top=Inches(.1); c.margin_bottom=Inches(.06)
            c.vertical_anchor=MSO_ANCHOR.MIDDLE; c.text_frame.word_wrap=True
            for k,line in enumerate(str(value).split('\n')):
                p=c.text_frame.paragraphs[0] if k==0 else c.text_frame.add_paragraph()
                p.line_spacing=1.1; p.space_after=Pt(2)
                r=p.add_run(); r.text=line; r.font.name=FONT
                r.font.size=Pt(size if i==0 or j!=result_col else size+2)
                r.font.bold=i==0 or j==result_col
                r.font.color.rgb=rgb(WHITE if i==0 else NAVY if j==result_col else DARK)
                ea=OxmlElement('a:ea'); ea.set('typeface',FONT); r._r.get_or_add_rPr().append(ea)
    return t

def card(s,x,y,w,h,value,label,size=29):
    rect(s,x,y,w,h,LIGHT)
    txt(s,x+.18,y+.15,w-.36,.52,value,size,True,RED)
    txt(s,x+.18,y+.77,w-.36,.42,label,13,False,GRAY)

# 01 — cover
s=slide('赛题三 · 初赛技术汇报','基于 Cortex-M0 的 81 阶 FIR 数字滤波器 SoC')
rect(s,0,.97,13.333333,2.52,NAVY)
txt(s,.7,1.32,12,.58,'基于 Cortex-M0 的 81 阶 FIR 数字滤波器',31,True,WHITE)
txt(s,.7,2.03,12,.58,'SoC 设计与实现',35,True,WHITE)
txt(s,.72,2.88,12,.3,'自研 AXI 互连 · 6 通道 DMA · 四核 FIR 加速器 · 64 位数据面（双时钟 70/130 MHz）',15,False,WHITE)
txt(s,.7,3.96,12,.35,'FIR 3.37 样本/拍（峰值 4）· DMA 1.02 GB/s · 全链误差 0 LSB · 板级实测通过',19,True,RED)
for x,value,label in [( .7,'3.37','样本/拍'),(3.85,'1.02','GB/s'),(7,'0','LSB'),(10.15,'130','MHz')]:
    card(s,x,4.71,2.48,1.36,value,label,34)
txt(s,.72,6.48,8,.3,'FPGA 平台：Xilinx Artix-7 XC7A100T',14,False,GRAY)
txt(s,10.1,6.48,2.5,.3,'2026 年 10 月',14,False,GRAY,PP_ALIGN.RIGHT)

# 02 — roadmap
s=slide('内容概览','从需求响应到板级实测，以可复现证据形成技术闭环')
items=[('项目背景与需求对照','命题要求逐条响应'),('系统架构与关键模块','互连 / DMA / FIR / 数据面演进'),('验证体系与上板实测','29 个测试台 + 真机全链路自检'),('性能、资源与架构创新','性能结果 / 资源占用 / 架构创新')]
for i,(a,b) in enumerate(items):
    x=.6+i*3.12
    rect(s,x,2.06,2.78,3.31,LIGHT)
    txt(s,x+.2,2.3,2.3,.62,f'0{i+1}',37,True,NAVY)
    txt(s,x+.2,3.28,2.38,.85,a,22,True,NAVY)
    txt(s,x+.2,4.42,2.38,.66,b,15,False,GRAY)
    if i<3: wire(s,x+2.79,3.72,x+3.05,3.72,True)
callout(s,'关键模块自研  →  全链功能验证  →  实机结果复现',6.08,20)

# 03 — requirements
s=slide('项目背景与需求对照','命题要求逐条响应')
rows=[['命题需求','实现情况'],['CPU：Cortex-M0（指定核，32 位）','集成于自研总线体系；CPU 域 70 MHz 运行\n板级实测通过'],['FIR：81 阶全硬件，误差 < 0.1%\n吞吐 ≥ 1 样本/拍','四核加速器 3.37 样本/拍（峰值 4）\n全链误差 0 LSB'],['总线：AXI 单拍 + Burst\n多主互连、无死锁','自研 2×4 Crossbar + 双桥\n协议专项用例全通过'],['DMA：6 通道独立配置\n存储器↔FIR / 存储器↔存储器 / UART','单引擎 + 6 配置集\n链式 / 长笔 / 外部触发，零差错'],['平台：FPGA 综合实现\n主频 ≥ 25 MHz','XC7A100T 实现收敛\n板级 130 MHz 全功能通过']]
table(s,.6,1.34,12.13,rows,[5.1,7.03],[.48,.84,.84,.84,.84,.84],16)
txt(s,.65,6.55,12,.28,'说明：标准实现收敛与板级全功能实测分别验证；板级演示时序说明见第 10 页。',11,False,GRAY)

# 04 — system architecture, DMA is also master
s=slide('系统架构总览','双时钟 · 双主互连 · 64 位数据面 · 除命题提供的 Cortex-M0 核外均自研')
rect(s,.6,1.33,2.22,4.6,LIGHT)
rect(s,3.02,1.33,2.64,4.6,LIGHT)
rect(s,5.86,1.33,6.87,4.6,LIGHT)
txt(s,.78,1.5,1.9,.3,'CPU 域 70 MHz',16,True,NAVY)
txt(s,3.2,1.5,2.3,.3,'五通道异步 AXI',16,True,NAVY)
txt(s,6.05,1.5,6.3,.3,'数据域 130 MHz',16,True,NAVY)
box(s,.8,2.24,1.82,1.03,'Cortex-M0','命题 IP · 32 位',size=17)
wire(s,1.71,3.27,1.71,3.69,True)
box(s,.8,3.69,1.82,1.15,'AHB→AXI 桥','自研',size=16)
box(s,3.22,3.69,2.24,1.15,'异步 AXI 桥','格雷码 FIFO\n+ 2FF 同步',size=17)
wire(s,2.62,4.27,3.22,4.27,True)
box(s,6.06,2.37,2.2,2.49,'2×4 Crossbar','译码 · 轮询仲裁\nID 路由\nCPU / DMA 双主',True,18)
wire(s,5.46,4.27,6.06,4.27,True)
for y,title,detail in [(1.99,'SRAM 64 KB','axi_merge64 双主合并'),(2.92,'FIR 四核加速器','64 位打包 · 双页乒乓'),(3.85,'DMA 6 通道','单引擎 + 6 配置集'),(4.78,'AXI→APB → UART','115200 8N1 演示')]:
    box(s,9.3,y,3.22,.83,title,size=17)
    # Compact descriptor inside device rectangle.
    txt(s,9.45,y+.49,2.93,.23,detail,11.5,False,GRAY,PP_ALIGN.CENTER)
    wire(s,8.26,3.04,8.73,3.04)
    wire(s,8.73,y+.42,9.3,y+.42,True)
wire(s,8.73,2.41,8.73,5.2)
wire(s,10.91,4.68,10.91,5.76)
wire(s,10.91,5.76,7.16,5.76)
wire(s,7.16,5.76,7.16,4.86,True)
txt(s,7.5,5.48,2.95,.22,'DMA 引擎 → AXI 主口',11,True,NAVY)
txt(s,.65,6.2,12,.3,'片内 64 KB 推断式 BRAM，指令 / 数据统一编址。',14,False,GRAY)
txt(s,.65,6.61,12,.3,'CPU 32 位单拍与 DMA 64 位突发，由 axi_merge64 合并接入 64 位从口。',14,False,GRAY)

# 05 — bus fabric
s=slide('自研互连：AHB→AXI 桥 + 2×4 Crossbar + AXI→APB','双主四从 · 独立译码 · 轮询仲裁 · ID 精确回程')
bullet_rows(s,[ 'AHB→AXI 桥：M0 单拍访问突发化；读 / 写 ID\n回程路由，支持多个未完成请求', '2×4 Crossbar：双主（CPU 桥 / DMA）× 四从\n（SRAM / FIR / DMA 寄存器 / APB）', '独立地址译码 + 轮询仲裁：写响应与读数据\n按 ID 精确回程，无死锁', 'AXI→APB 桥：UART 寄存器访问\n16 级 FIFO，115200 8N1 演示', '协议合规：单拍 / Burst 全组合专项用例；\n非法地址默认从口安全响应'],w=7.25,step=.86,size=17)
box(s,8.19,1.6,1.97,.8,'CPU 桥',size=18)
box(s,10.7,1.6,1.97,.8,'DMA',size=18)
wire(s,9.18,2.4,9.18,2.91,True); wire(s,11.68,2.4,11.68,2.91,True)
box(s,8.19,2.91,4.48,1.04,'2×4 AXI Crossbar','译码 / 仲裁 / 路由',True,21)
wire(s,10.43,3.95,10.43,4.35)
wire(s,9.18,4.35,11.68,4.35)
for x,y,name in [(8.19,4.65,'SRAM'),(10.7,4.65,'FIR'),(8.19,5.5,'DMA 寄存器'),(10.7,5.5,'APB')]:
    wire(s,x+.99,4.35,x+.99,y,True)
    box(s,x,y,1.97,.6,name,size=15)
callout(s,'全部互连自研，不依赖第三方 IP',6.41,19)

# 06 — DMA
s=slide('DMA 控制器：单引擎 + 6 配置集','共享执行引擎，通道独立配置；链式与外部事件驱动硬件接力')
bullet_rows(s,[ '6 通道独立配置、同时挂起、轮询排队执行', '短笔 / 长笔：单笔 ≤256 拍，\n自动按 4 KB 边界拆分', '读写全流水：64 深环形队列 + 两级流水', '硬件链式：前序完成自动触发下一通道\nNEXT_CH', '外部事件触发：FIR done 上升沿直驱，\n“搬运 → 计算 → 搬运”全硬件接力', '错误安全：非法参数 / 非 OKAY 响应\n置错并停止链式'],w=7.1,step=.85,size=17)
for y,value,label,size in [(1.37,'2051 LUT / 1493 FF','DMA 整模块资源',25),(2.69,'56% → 96.5%','带宽效率提升',28),(4.01,'754 MB/s','板级 8 KB 短块实测',30),(5.33,'1.02 GB/s','纯 DMA 峰值 · 98% 效率（仿真）',30)]:
    card(s,8.35,y,4.38,1.15,value,label,size)

# 07 — FIR
s=slide('FIR 加速器：对称折叠 + 四相位四引擎','核吞吐逐拍仿真 · N=256 块级测量 · 峰值 4 样本/拍')
bullet_rows(s,[ '81 阶对称折叠：82 抽头 → 41 唯一系数，\n每样本乘加减半', '四相位四引擎：164 个乘加/拍\nDSP48E1 PCOUT→PCIN 级联链 + 两级汇总树', '峰值 4 样本/拍：每拍消化 1 个 64 位字\n（4 样本）', '64 位打包 + 双页乒乓：搬运与计算\n跨块重叠，块间零等待', '全链路误差 0 LSB（逐位一致）\n@130 MHz ≈ 438 MSa/s（峰值 520）'],w=6.65,step=.88,size=17)
data=CategoryChartData(); data.categories=['单核','双核','四核']; data.add_series('样本/拍',[.83,1.41,3.37]); data.add_series('峰值',[4,4,4])
chart=s.shapes.add_chart(XL_CHART_TYPE.COLUMN_CLUSTERED,Inches(7.67),Inches(1.96),Inches(4.91),Inches(3.92),data).chart
chart.has_legend=False
chart.has_title=False
chart.chart_style=10
axis=chart.value_axis; axis.minimum_scale=0; axis.maximum_scale=4; axis.major_unit=1
axis.tick_labels.font.name=FONT; axis.tick_labels.font.size=Pt(12)
axis.has_major_gridlines=True; axis.major_gridlines.format.line.color.rgb=rgb(BORDER)
axis.major_tick_mark=XL_TICK_MARK.NONE; axis.minor_tick_mark=XL_TICK_MARK.NONE
chart.category_axis.tick_labels.font.name=FONT; chart.category_axis.tick_labels.font.size=Pt(15)
chart.category_axis.major_tick_mark=XL_TICK_MARK.NONE
plot=chart.plots[0]; plot.gap_width=80; plot.has_data_labels=True
plot.data_labels.position=XL_LABEL_POSITION.OUTSIDE_END
plot.data_labels.font.size=Pt(20); plot.data_labels.font.bold=True; plot.data_labels.font.color.rgb=rgb(NAVY)
plot.data_labels.number_format='0.00'
series=chart.series[0]; series.format.fill.solid(); series.format.fill.fore_color.rgb=rgb(NAVY); series.format.line.fill.background()
for index,point in enumerate(series.points):
    label=point.data_label
    label.font.name=FONT; label.font.size=Pt(20); label.font.bold=True
    label.font.color.rgb=rgb(RED if index==2 else NAVY)
    label.position=XL_LABEL_POSITION.OUTSIDE_END
    dl=label._get_or_add_dLbl()
    dl.find('{http://schemas.openxmlformats.org/drawingml/2006/chart}showVal').set('val','1')
    nf=OxmlElement('c:numFmt'); nf.set('formatCode','0.00'); nf.set('sourceLinked','0'); dl.insert(1,nf)
# Native combo chart: the second series is a peak reference line on the same axes.
area=chart._chartSpace.chart.plotArea
bar=area.find('{http://schemas.openxmlformats.org/drawingml/2006/chart}barChart')
peak=bar.findall('{http://schemas.openxmlformats.org/drawingml/2006/chart}ser')[1]
bar.remove(peak)
line_chart=OxmlElement('c:lineChart')
group=OxmlElement('c:grouping'); group.set('val','standard'); line_chart.append(group)
sp=OxmlElement('c:spPr'); ln=OxmlElement('a:ln'); ln.set('w','19050')
solid=OxmlElement('a:solidFill'); sc=OxmlElement('a:srgbClr'); sc.set('val',NAVY); solid.append(sc); ln.append(solid)
dash=OxmlElement('a:prstDash'); dash.set('val','dash'); ln.append(dash); sp.append(ln); peak.insert(3,sp)
marker=OxmlElement('c:marker'); symbol=OxmlElement('c:symbol'); symbol.set('val','none'); marker.append(symbol); peak.insert(4,marker)
line_chart.append(peak)
import copy
for ax in bar.findall('{http://schemas.openxmlformats.org/drawingml/2006/chart}axId'): line_chart.append(copy.deepcopy(ax))
area.insert(1,line_chart)
for element in chart._chartSpace.iter('{http://schemas.openxmlformats.org/drawingml/2006/main}defRPr'):
    ea=OxmlElement('a:ea'); ea.set('typeface',FONT); element.append(ea)
txt(s,10.13,1.84,2.38,.28,'峰值参考线：4 样本/拍',12,True,NAVY,PP_ALIGN.RIGHT)
txt(s,7.76,1.48,4.9,.32,'核吞吐对比（样本/拍）',18,True,NAVY)
callout(s,'3.37 样本/拍 = 命题要求的 3.4 倍',6.3,22)

# 08 — evolution
s=slide('数据面演进：70 → 双时钟 130 → 64 位','提频解决时钟瓶颈，拓宽解决带宽瓶颈')
rows=[['配置','带宽','全链延迟','关键手段'],['单时钟 70 MHz','270 MB/s','10.9 µs\n（765 拍）','长笔传输\n效率 96.5%'],['双时钟\n70 + 130 MHz','502 MB/s\n（1.86×）','5.9 µs','自研五通道\n异步 AXI 桥'],['第二代\n64 位数据面','1020 MB/s\n（1.99×）','流式再快 4.1%','axi_merge64\n+ 三处 64 位化']]
table(s,.6,1.54,12.13,rows,[3.05,2.78,2.73,3.57],[.56,1.1,1.1,1.1],18,1)
rect(s,.6,5.77,12.13,1.02,NAVY)
txt(s,.8,5.94,11.73,.3,'板级演示采用 130 MHz（数据域 130.000 MHz）',18,True,WHITE)
txt(s,.8,6.36,11.73,.29,'异步桥 = 格雷码异步 FIFO + 2FF 同步 + W 通道 AW 门控；64 位化零侵入，接口与寄存器语义不变。',12.5,False,WHITE)

# 09 — verification pyramid
s=slide('验证体系：三层验证 + 29 个测试台','模块、集成与系统逐层闭环；RTL / C / Python 三方对拍')
for x,y,w,h,title,detail in [(1.57,1.66,3.32,1.13,'系统级','含 CPU 固件'),(1.05,2.95,4.36,1.13,'集成级','不含 CPU'),(.6,4.24,5.26,1.13,'模块级','覆盖全部自研模块')]:
    poly=s.shapes.add_shape(MSO_SHAPE.TRAPEZOID,Inches(x),Inches(y),Inches(w),Inches(h))
    poly.fill.solid(); poly.fill.fore_color.rgb=rgb(NAVY); poly.line.fill.background()
    poly._element.spPr.append(OxmlElement('a:effectLst'))
    txt(s,x+.25,y+.17,w-.5,.36,title,22,True,WHITE,PP_ALIGN.CENTER)
    txt(s,x+.25,y+.7,w-.5,.28,detail,14,False,WHITE,PP_ALIGN.CENTER)
txt(s,.78,5.69,5.05,.62,'29 个测试台',30,True,RED,PP_ALIGN.CENTER)
bullet_rows(s,[ '29 个测试台覆盖模块、子系统与全系统\n含纯 DMA 带宽专测、四核全系统直测', 'Python 金标准“三方对拍”：RTL 仿真 /\nC 固件自检 / Python 模型，两方可独立比对', '核级裁决 TB：同向量绕过系统直灌 FIR 核，\n快速二分定位边界问题', '64/128/256 块长误差 0 LSB\nSTREAM 乒乓 A/B 逐位一致', '综合与实现 0 错误 0 关键警告\n问题均在仿真与综合阶段解决'],x=6.43,y=1.58,w=6.3,step=.94,size=16.5)
txt(s,6.63,6.38,5.9,.3,'标准实现结果；板级演示时序说明见第 10 页。',11,False,GRAY)

# 10 — board results
s=slide('上板实测（一）：全链路自检一次通过','QMTECH 悟空核心板（XC7A100T）· 115200 8N1')
rect(s,.6,1.4,5.88,3.99,NAVY)
txt(s,.88,1.61,5.27,.27,'UART  /  启动自检输出',12,True,WHITE)
wire(s,.88,2.02,6.2,2.02,color='526985',width=1)
terminal='Hello\nFIR N=64 err=0\nFIR N=128 err=0\nFIR N=256 err=0\nFIR DEMO PASS\nSTREAM cyc=3973 perblk=993\nSTREAM err=0\nSTREAM PASS'
txt(s,.88,2.2,5.27,3.04,terminal,18,False,GREEN,font='Consolas')
bullet_rows(s,[ '全链路自检：CPU → AXI → DMA → FIR\n→ 回读 → 比对', '三种块长 64/128/256\n误差全部 0 LSB（逐位一致）', '流式乒乓 A/B 双跑逐位验证\nSTREAM PASS', '板级资源：LUT 11431 / FF 7031\nBRAM 16 / DSP 167', '130 MHz 全功能通过\n含故障注入自检演示'],x=6.88,y=1.45,w=5.85,step=.91,size=17)
rect(s,.6,5.66,5.88,.68,LIGHT,BORDER)
txt(s,.79,5.87,5.5,.28,'板卡实拍 / 串口原始截图预留位置',13,False,GRAY,PP_ALIGN.CENTER)
txt(s,.65,6.67,12,.25,'说明：标准 64 位实现时序收敛；130 MHz 板级演示 WNS −0.145 ns、47 个负裕量端点，实机全功能通过。',10.3,False,GRAY)

# 11 — performance and fault injection
s=slide('上板实测（二）：性能报告 + 故障注入','串口 p 查看性能；串口 e 触发故障注入，现场可重复验证')
rect(s,.6,1.4,5.87,2.01,LIGHT)
txt(s,.83,1.61,5.4,.36,'p → 板载性能报告',21,True,NAVY)
txt(s,.83,2.09,5.4,.29,'SysTick 硬件计数 · DMA 8 KB SRAM→SRAM',14,False,GRAY)
txt(s,.83,2.54,5.4,.5,'760 拍 / 754 MB/s',30,True,RED)
txt(s,.83,3.06,5.4,.25,'FIR N=256 端到端：含 CPU 调度',13,False,GRAY)
txt(s,.65,3.79,5.7,.36,'e → 故障注入自检',21,True,NAVY)
for i,(a,b) in enumerate([('RUN1 正常','0'),('RUN2 改坏系数','5077'),('RUN3 恢复','0')]):
    x=.6+i*2.0
    rect(s,x,4.4,1.86,1.46,LIGHT)
    txt(s,x+.1,4.59,1.66,.32,a,13,True,NAVY,PP_ALIGN.CENTER)
    txt(s,x+.1,5.06,1.66,.51,b,32,True,RED if i==1 else NAVY,PP_ALIGN.CENTER)
    if i<2: wire(s,x+1.87,5.22,x+1.98,5.22,True)
txt(s,.8,6.06,5.47,.31,'err：0 → 5077 → 0',18,True,NAVY)
rect(s,6.85,1.4,5.88,4.98,LIGHT)
txt(s,7.13,1.7,5.31,.4,'为什么故障注入重要',23,True,NAVY)
bullet_rows(s,[ '改坏系数，误差立即跳变：\n比对发生在硬件真实计算路径上', '两轮对照 + 恢复：\n验证自检能检测故障并恢复归零', '现场可复现：\n串口敲一个键即可'],x=7.14,y=2.48,w=5.07,step=1.15,size=18)
callout(s,'硬件计时 + 故障注入，让性能与正确性都有直接证据。',6.52,18)

# 12 — key metrics
s=slide('性能指标汇总','四项指标数字来源明确：FIR 核吞吐 / DMA 纯转移 / 板级主频 / 仿真全链延迟')
rows=[['指标','结果','说明'],['FIR 吞吐','3.37 样本/拍\n（峰值 4）','@130 MHz ≈ 438 MSa/s\n要求 ≥1，为要求 3.4 倍'],['DMA 带宽','1.02 GB/s','仿真纯转移 98% 效率\n板上 8 KB 实测 754 MB/s'],['主频','CPU 70 MHz\n+ 数据域 130 MHz','板级实测运行\nUART 115200 波特率自证时钟'],['系统延迟','5.9 µs','全链 765 拍（256 点长笔块）\n单时钟 10.9 µs']]
table(s,.6,1.44,12.13,rows,[2,4.2,5.93],[.56,1.05,1.05,1.05,1.05],17,1)
txt(s,.65,6.32,12,.35,'全部数字可复现——板级来自片内 SysTick 硬件计数器，仿真来自逐拍金标准。',14,True,NAVY)
txt(s,.65,6.76,12,.24,'CPU 70 MHz 为名义值；板级演示 CPU 实际 70.27 MHz，754 MB/s 按固件 70 MHz 常数换算。',10.5,False,GRAY)

# 13 — resources and innovation
s=slide('资源占用与架构创新','以共享引擎、对称折叠、跨域与数据面合并控制资源开销')
table(s,.6,1.48,5.0,[['资源','占用'],['LUT','11431（18.03%）'],['FF','7031（5.54%）'],['BRAM','16（11.85%）'],['DSP48E1','167（69.58%）']],[1.55,3.45],[.52,.85,.85,.85,.85],18,1)
txt(s,.65,5.71,4.9,.34,'板级构建 · XC7A100T',15,False,GRAY)
innovations=[('硬件链式 DMA','通道完成自动接力，无需 CPU 干预'),('单引擎 + 6 配置集','面积约为六引擎方案的 1/6'),('对称折叠 + 四相位四引擎','峰值 4 样本/拍'),('五通道异步 AXI 桥','CPU / 数据域解耦，130 MHz 收敛'),('axi_merge64','32 位 CPU 与 64 位 DMA 双主合并接入，零侵入升级')]
for i,(a,b) in enumerate(innovations):
    y=1.44+i*1.02
    rect(s,6.1,y,.48,.48,NAVY)
    txt(s,6.1,y+.08,.48,.3,str(i+1),17,True,WHITE,PP_ALIGN.CENTER)
    txt(s,6.79,y+.01,5.89,.35,a,18,True,NAVY)
    txt(s,6.79,y+.48,5.89,.44,b,14,False,GRAY)
txt(s,.65,6.54,5.08,.36,'面积 1/6 为架构估算；130 MHz 收敛指标准实现。',10.5,False,GRAY)

# 14 — close
s=slide('总结','完整自研链路 · 可复现性能 · 板级实机验证')
txt(s,.9,1.83,11.53,.48,'一条完整自研链路',31,True,NAVY,PP_ALIGN.CENTER)
txt(s,.9,2.63,11.53,.4,'从 RTL、验证、驱动到板级实测全部打通',24,True,NAVY,PP_ALIGN.CENTER)
txt(s,.9,3.53,11.53,.77,'功能正确（0 LSB）· 性能达标（3.4 倍余量）\n资源可控 · 实机验证',20,False,GRAY,PP_ALIGN.CENTER)
rect(s,.6,5.02,12.13,1.42,NAVY)
for i,(v,u) in enumerate([('3.37','样本/拍'),('1.02','GB/s'),('130','MHz'),('5.9','µs'),('0','LSB')]):
    x=.6+i*2.426
    txt(s,x+.12,5.23,2.186,.6,v,35,True,WHITE,PP_ALIGN.CENTER)
    txt(s,x+.12,5.97,2.186,.25,u,14,False,WHITE,PP_ALIGN.CENTER)
    if i<4: wire(s,x+2.426,5.29,x+2.426,6.2,color='526985',width=1)
txt(s,11.8,6.66,.8,.27,'Q&A',12,False,GRAY,PP_ALIGN.RIGHT)

# Consistent footers, speaker notes and timed automatic playback.
assert len(prs.slides)==14 and sum(TIMES)==480
for i,s in enumerate(prs.slides):
    wire(s,.6,7.02,12.73,7.02,color=BORDER,width=.6)
    txt(s,.6,7.15,6,.2,'赛题三 · 初赛汇报',9,False,GRAY)
    txt(s,11.52,7.13,1.21,.23,f'{i+1:02d} / 14',10,True,NAVY,PP_ALIGN.RIGHT)
    assert 20<=len(NOTES[i])<=40,(i+1,len(NOTES[i]))
    s.notes_slide.notes_text_frame.text=NOTES[i]
    transition=OxmlElement('p:transition'); transition.set('advClick','1'); transition.set('advTm',str(TIMES[i]*1000))
    s._element.insert(2,transition)
prs.save(OUT)

# Companion recording sheet: pacing and short cue notes outside the slide canvas.
lines=['# 初赛汇报录制节奏','', '共 14 页，建议总时长 8 分钟（480 秒）。每页备注已写入 PPT，自动换页时长已设置。', '', '| 页码 | 标题 | 时段 | 时长 | 演讲提示 |', '|---|---|---|---|---|']
elapsed=0
for i,s in enumerate(prs.slides):
    start=f'{elapsed//60:02d}:{elapsed%60:02d}'; elapsed+=TIMES[i]; end=f'{elapsed//60:02d}:{elapsed%60:02d}'
    title=s.shapes[1].text
    lines.append(f'| {i+1} | {title} | {start}–{end} | {TIMES[i]} 秒 | {NOTES[i]} |')
lines+=['', 'P10 下方保留真实板卡照片 / 串口截图位置，终端文字为验收记录的原样摘录。', '', '数字来源：3.37 样本/拍为 FIR 核逐拍仿真；1.02 GB/s 为纯 DMA 仿真带宽；754 MB/s 为板上 8 KB 短块实测。标准 64 位实现 130 MHz 收敛与板级演示全功能通过分别表述；板级演示 WNS −0.145 ns、47 个负裕量端点见第 10 页。']
(OUT.parent/'初赛技术汇报_录制节奏.md').write_text('\n'.join(lines),encoding='utf-8')
print(json.dumps({'pptx':str(OUT),'slides':len(prs.slides),'seconds':sum(TIMES),'notes_lengths':[len(n) for n in NOTES]},ensure_ascii=False))
