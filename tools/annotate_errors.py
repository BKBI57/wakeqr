"""Turn compiler / XCTest errors in an xcodebuild log into GitHub annotations.

Annotations are readable through the API even when the raw log is not.
Usage: python3 tools/annotate_errors.py build.log
"""
import re
import sys

seen = set()
pattern = re.compile(r"^(/[^:]+):(\d+):(?:\d+:)? error: (.*)$")
for line in open(sys.argv[1], errors="replace"):
    line = line.rstrip()
    m = pattern.match(line)
    if m:
        path, num, msg = m.groups()
        rel = path.split("/work/", 1)[-1].split("/", 2)[-1] if "/work/" in path else path
        key = (rel, num, msg)
        if key in seen:
            continue
        seen.add(key)
        print(f"::error file={rel},line={num}::{msg}")
    elif " error: " in line or line.startswith("error:") or "** BUILD FAILED **" in line or "** TEST FAILED **" in line:
        if line not in seen:
            seen.add(line)
            print(f"::error::{line[:900]}")
print("---- last lines ----")
print("".join(open(sys.argv[1], errors="replace").readlines()[-40:]))
