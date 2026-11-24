# 报告入口

正式提交要求与原文件盘点见[决赛提交物清单](../../提交/决赛提交物清单.md)。当前49页PDF与LaTeX已有，必交Word尚未更新，整套材料未齐。


- **当前决赛完整版**：[决赛技术报告.pdf](决赛技术报告.pdf)，49页；[可编辑LaTeX源文件](决赛技术报告.tex)。以50页初赛原稿为底稿，完整覆盖任务、算法推导、总体架构、详细模块设计、创新、验证、资源性能及7项附录，决赛修改整合进对应章节。更新日期2026-11-24，直接呈现已完成设计与实测结果，移除版本代号、日期进度、未采用方案及交接提醒。
- **初赛原稿**：[技术报告.tex](技术报告.tex)及同名PDF/Word保留为历史对照，不当作当前决赛成绩。
- **完整PPT提纲**：[完整项目逐页提纲与创新点对照](../决赛/从初赛到决赛的创新点与PPT提纲.md)。按赛题第10.1条改为15页总计，覆盖完整作品，讲解视频按8分钟准备；问答资料另存，未制作新的PPT文件。
- **视频准备**：[纯串口脚本](../决赛/串口演示视频脚本与录制清单.md)。本轮未录制新视频。
- **排期与版本**：[新安排](../决赛/11月26材料与12月3演示安排.md)、[baseline](../决赛/BASELINE与工作日志.md)。11月26日交材料，优化可继续至12月3日，视频可纯串口并在12月3日前完成。

## 重编译

在仓库根目录，使用已安装的TeX Live / XeLaTeX：

```powershell
New-Item -ItemType Directory -Force logs/final_report_rebuild
xelatex -interaction=nonstopmode -halt-on-error -output-directory logs/final_report_rebuild doc/报告/决赛技术报告.tex
xelatex -interaction=nonstopmode -halt-on-error -output-directory logs/final_report_rebuild doc/报告/决赛技术报告.tex
```

核对成功、目录页码和PDF渲染后，再将新PDF复制至本目录。参数使用独立的`-output-directory`参数和值，避免本机latexmk包装器对等号参数的拆分问题。完整版编译记录、48页渲染检查及材料哈希清单在`logs/final_report_20261124/`，不随Git默认提交。

先前13页压缩版仅保留于日志目录的 condensed_v1/，已由当前完整版替代。

L077材料更新：48页PDF已写入音频扩展计划、离线签核及首次板上数字初验，明确模拟音源/出声待验，11月26日以L054纯串口展示。PPT提纲第14页及结论已同步，实际PPT与必交Word仍待更新；当前板上已恢复L054。

报告全文措辞修订：内部日志/版本与候选取舍继续保留在baseline；报告只呈现完成的设计、实验方法和结果。摘要无音频进度说明，关键词4个。编译及48页渲染核对见logs/report_editorial_1124/。

术语与图文排版修订：GOLDEN MODEL统一为位精确参考模型；图1重排连线并明确六通道DMA与128位共享搬运引擎；修正引号、示意说明及代码注释对齐。当前49页PDF编译与渲染核对见logs/report_revision_1124b/，此前48页记录保留为历史。

图1版式修订：改为三层四列对齐框图，统一模块尺寸，采用正交连线；最终仍49页，图页复核记录见logs/report_architecture_1124/。
