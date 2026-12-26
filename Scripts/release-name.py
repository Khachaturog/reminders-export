#!/usr/bin/env python3
"""Compute a stable, safe versioned asset stem from the actual bundle version."""
import plistlib
import re
import sys
with open(sys.argv[1], "rb") as f:
    version = plistlib.load(f)["CFBundleShortVersionString"]
if not isinstance(version, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
    raise SystemExit("Expected a numeric MAJOR.MINOR.PATCH bundle version")
print(f"RemindersExport-{version}-macOS")
