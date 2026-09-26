import sys
from pypdf import PdfReader

pdf_path = r"e:\四邮四电\3 赛题三：芯片设计与应用赛道-带高阶 FIR 数字滤波器的 SoC 处理器设计（飞腾信息技术有限公司）.pdf"
out_path = r"e:\四邮四电\赛题三_文本.txt"

reader = PdfReader(pdf_path)
print("pages:", len(reader.pages))
with open(out_path, "w", encoding="utf-8") as f:
    for i, page in enumerate(reader.pages):
        text = page.extract_text() or ""
        f.write(f"\n===== PAGE {i+1} =====\n")
        f.write(text)
        f.write("\n")
print("saved:", out_path)
