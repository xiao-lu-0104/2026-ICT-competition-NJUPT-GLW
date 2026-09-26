"""快速浏览 PDF 指定页的文字（读 ARM 文档、赛题等都靠它）。

用法:
    python scripts/read_pdf.py "<pdf路径>" [起始页] [结束页]

示例:
    python scripts/read_pdf.py "e:\\xx\\guide.pdf" 3 6
"""

import sys

from pypdf import PdfReader


def main() -> None:
    if len(sys.argv) < 2:
        print(__doc__)
        return

    path = sys.argv[1]
    start = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    end = int(sys.argv[3]) if len(sys.argv) > 3 else start

    reader = PdfReader(path)
    print(f"### 文件: {path}")
    print(f"### 总页数: {len(reader.pages)}")

    for i in range(max(0, start - 1), min(end, len(reader.pages))):
        print(f"\n----- 第 {i + 1} 页 -----")
        print(reader.pages[i].extract_text() or "(无文本)")


if __name__ == "__main__":
    main()
