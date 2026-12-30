#!/usr/bin/env python3
"""Đưa kết quả XCUITest thành annotation của GitHub Actions và đặt tên lại ảnh chụp.

Dùng trong .github/workflows/uitest.yml:  python3 tools/uitest_report.py <tên> <thư-mục-kết-quả>
Thư mục kết quả chứa test.log, summary.json (xcresulttool get test-results summary)
và shots/ (xcresulttool export attachments). Log và summary có thể thiếu khi bước trước bị cắt giữa chừng.

Annotation là thứ duy nhất đọc được mà không cần đăng nhập GitHub, nên đưa đủ lý do hỏng vào đó.
"""
import json
import os
import re
import sys

# Hai dạng xcodebuild hay in:
#   Test Case '-[Target.Class testName]' passed (12.345 seconds).
#   Test case 'Class.testName()' passed on 'iPhone' (12.345 seconds)
CASE = re.compile(r"Test [Cc]ase '(?:-\[\S+ (\w+)\]|[\w.]*?(\w+)\(\))' (passed|failed)(?: on '[^']*')? \((\d+)")
# Dòng lỗi của XCTest hoặc của trình biên dịch/xcodebuild.
ERROR = re.compile(r"error:|Testing failed|[Uu]nable to|Test crashed|\*\* TEST[A-Z ]* FAILED")


def annotate(level, title, message):
    """Annotation chỉ có một dòng; dấu % phải mã hóa."""
    text = " ".join(str(message).split())[:1500]
    text = text.replace("%", "%25")
    print(f"::{level} title={title}::{text}")


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return ""


def report(name, folder):
    title = f"uitest-{name}"
    log = read(os.path.join(folder, "test.log"))
    try:
        summary = json.loads(read(os.path.join(folder, "summary.json")))
    except ValueError:
        summary = {}

    cases = [f"{m[1] or m[2]} {m[3]} ({m[4]} giây)" for m in CASE.finditer(log)]
    if cases:
        annotate("notice", title, "Từng test: " + "; ".join(cases))

    total = summary.get("totalTestCount")
    if total:
        annotate("notice", title, "chạy {0}, đạt {1}, hỏng {2}, bỏ qua {3}".format(
            total, summary.get("passedTests"), summary.get("failedTests"), summary.get("skippedTests")))
        for failure in summary.get("testFailures", [])[:5]:
            annotate("error", title, f"{failure.get('testName')}: {failure.get('failureText')}")
    else:
        annotate("error", title, "Không đọc được summary: lỗi build, Simulator hoặc test bị cắt giữa chừng.")

    if not total or summary.get("failedTests"):
        lines = list(dict.fromkeys(ln.strip() for ln in log.splitlines() if ERROR.search(ln)))
        for line in lines[:4]:
            annotate("error", title, line)


def rename_shots(folder):
    shots = os.path.join(folder, "shots")
    try:
        manifest = json.loads(read(os.path.join(shots, "manifest.json")))
    except ValueError:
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
    sys.stdout.reconfigure(encoding="utf-8")
    report(sys.argv[1], sys.argv[2])
    rename_shots(sys.argv[2])
