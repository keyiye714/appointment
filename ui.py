# -*- coding: utf-8 -*-
"""dump 模拟器当前界面并打印可见控件的文字与坐标。
用法: python ui.py [关键字]   —— 给了关键字就只打印 text/hint 含它的节点
"""
import io, json, os, subprocess, sys

HDC = r"D:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
# 机器上挂过不止一个 target（模拟器 + 残留的真机记录），不指定就报
# "need connect-key"，而且 dump 会静默失败、留下上一次的旧 json 让人以为界面没变
TARGET = "127.0.0.1:5555"
TMP = "/data/local/tmp/ui.json"
# 临时文件落到脚本同目录，换电脑/换盘都不用改
LOCAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ui.json")


def dump():
    subprocess.run([HDC, "-t", TARGET, "shell", "uitest dumpLayout -p " + TMP],
                   capture_output=True)
    subprocess.run([HDC, "-t", TARGET, "file", "recv", TMP, LOCAL], capture_output=True)
    with io.open(LOCAL, encoding="utf-8") as f:
        return json.load(f)


def walk(node, out):
    a = node.get("attributes", {})
    text = a.get("text") or a.get("hint") or ""
    if text:
        out.append((text, a.get("bounds", ""), a.get("type", "")))
    for c in node.get("children", []):
        walk(c, out)


def center(bounds):
    """'[x1,y1][x2,y2]' -> (cx, cy)"""
    nums = bounds.replace("[", " ").replace("]", " ").replace(",", " ").split()
    x1, y1, x2, y2 = (int(n) for n in nums[:4])
    return (x1 + x2) // 2, (y1 + y2) // 2


if __name__ == "__main__":
    kw = sys.argv[1] if len(sys.argv) > 1 else ""
    out = []
    walk(dump(), out)
    for t, b, ty in out:
        if kw and kw not in t:
            continue
        print(t, b, center(b), ty)
