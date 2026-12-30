#!/usr/bin/env python3
"""Đưa kết quả XCUITest thành annotation của GitHub Actions và đặt tên lại ảnh chụp.

Dùng trong .github/workflows/uitest.yml:  python3 tools/uitest_report.py <tên> <thư-mục-kết-quả>
Thư mục kết quả chứa summary.json (xcresulttool get test-results summary), test.log
và shots/ (xcresulttool export attachments).
"""
import json
import os
import re
import sys


def annotate(level, title, message):
    """Annotation chỉ có một dòng; dấu % phải mã hóa."""
    text = " ".join(str(message).split())[:1500]
    text = text.replace("%", "%25")
    print(f"::{level} title={title}::{text}")


def report(name, folder):
    title = f"uitest-{name}"
    summary = {}
    try:
        with open(os.path.join(folder, "summary.json"), encoding="utf-8") as f:
            summary = json.load(f)
    except (OSError, ValueError):
        pass

    if not summary.get("totalTestCount"):
        annotate("error", title, "Không có test nào chạy (lỗi build hoặc Simulator).")
        try:
            with open(os.path.join(folder, "test.log"), encoding="utf-8", errors="replace") as f:
                lines = [ln for ln in f if re.search(r"error:|Testing failed|unable to|Unable to", ln)]
        except OSError:
            lines = []
        for line in list(dict.fromkeys(lines))[:8]:
            annotate("error", title, line)
        return

    annotate("notice", title, "chạy {0}, đạt {1}, hỏng {2}, bỏ qua {3}".format(
        summary.get("totalTestCount"), summary.get("passedTests"),
        summary.get("failedTests"), summary.get("skippedTests")))
    for failure in summary.get("testFailures", [])[:8]:
        annotate("error", title, f"{failure.get('testName')}: {failure.get('failureText')}")


def rename_shots(folder):
    shots = os.path.join(folder, "shots")
    try:
        with open(os.path.join(shots, "manifest.json"), encoding="utf-8") as f:
            manifest = json.load(f)
    except (OSError, ValueError):
        return
    for test in manifest:
        test_name = re.sub(r"\W+", "", str(test.get("testIdentifier", "")).split("/")[-1])
        for item in test.get("attachments", []):
            source = os.path.join(shots, item.get("exportedFileName", ""))
            # Tên gợi ý có dạng "ten_0_UUID.png": bỏ phần số thứ tự và UUID.
            human = re.sub(r"_\d+_[0-9A-Fa-f-]{36}", "", item.get("suggestedHumanReadableName", ""))
            human = re.sub(r"[^\w.-]+", "-", human)
            if human and os.path.isfile(source):
                os.replace(source, os.path.join(shots, f"{test_name}--{human}"))


if __name__ == "__main__":
    report(sys.argv[1], sys.argv[2])
    rename_shots(sys.argv[2])
