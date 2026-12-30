#!/usr/bin/env python3
"""The Watch app stays under Apple's size limit.

App Store Connect rejects a build whose watchOS app is over 75 MB on one Watch
(ITMS-90389), and only says so by email after the upload. Build 1388 was lost that
way. This measures an archive the same way before it is uploaded: every file, with
only the largest architecture of each binary, since a Watch gets just one.

Usage: check-watch-size.py <Cadence.xcarchive or a .app>
"""
import struct
import sys
from pathlib import Path

APPLE_LIMIT = 75_000_000
# Apple measured build 1388 about as large as this script does; keep a margin.
BUDGET = 72_000_000


def thinned(path):
    size = path.stat().st_size
    with path.open("rb") as file:
        header = file.read(8)
        if len(header) < 8 or header[:4] != b"\xca\xfe\xba\xbe":
            return size
        count = struct.unpack(">I", header[4:])[0]
        if count > 8:
            return size
        return max(struct.unpack(">5I", file.read(20))[3] for _ in range(count))


def main():
    root = Path(sys.argv[1])
    app = root if root.suffix == ".app" else next(root.glob("Products/Applications/*.app/Watch/*.app"), None)
    if app is None or not app.is_dir():
        sys.exit(f"error: no Watch app in {root}")
    sizes = {p.relative_to(app): thinned(p) for p in app.rglob("*") if p.is_file() and not p.is_symlink()}
    total = sum(sizes.values())
    print(f"Watch app: {total / 1e6:.1f} MB on one Watch (budget {BUDGET / 1e6:.0f}, Apple's limit {APPLE_LIMIT / 1e6:.0f})")
    if total <= BUDGET:
        return
    for path, size in sorted(sizes.items(), key=lambda item: -item[1])[:10]:
        print(f"  {size / 1e6:6.1f} MB  {path}")
    sys.exit("error: the Watch app is too large for the App Store")


if __name__ == "__main__":
    main()
