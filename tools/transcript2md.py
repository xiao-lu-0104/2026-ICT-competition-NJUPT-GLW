"""把 VS Code Copilot Chat 的会话转录（transcripts/*.jsonl）转成可读的 Markdown。

用法:
    python transcript2md.py <transcript.jsonl> <输出.md>

示例:
    python transcript2md.py "..\doc\chat_backup\8cc0a6f4_完整会话_9.20-9.26.jsonl" "..\doc\chat_backup\8cc0a6f4_完整会话.md"
"""

import json
import sys


def main() -> None:
    if len(sys.argv) != 3:
        print(__doc__)
        return

    src, dst = sys.argv[1], sys.argv[2]
    out = [f"# 会话转录整理\n\n> 源文件: `{src}`\n"]
    n_user = 0
    n_asst = 0

    with open(src, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                ev = json.loads(line)
            except json.JSONDecodeError:
                continue

            ev_type = ev.get("type")
            data = ev.get("data") or {}
            ts = ev.get("timestamp", "")

            if ev_type == "session.start":
                out.append(f"- 会话开始: {data.get('startTime', '')}"
                           f"（VS Code {data.get('vscodeVersion', '')}）\n\n---\n")
            elif ev_type == "user.message":
                n_user += 1
                content = (data.get("content") or "").strip()
                out.append(f"\n## 用户（#{n_user}）\n\n> {ts}\n\n{content}\n")
            elif ev_type == "assistant.message":
                content = (data.get("content") or "").strip()
                if content:
                    n_asst += 1
                    out.append(f"\n## 助手（#{n_asst}）\n\n> {ts}\n\n{content}\n")

    with open(dst, "w", encoding="utf-8") as f:
        f.write("\n".join(out))

    print(f"OK: {n_user} 条用户消息, {n_asst} 条助手消息 -> {dst}")


if __name__ == "__main__":
    main()
