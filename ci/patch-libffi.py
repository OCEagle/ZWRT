#!/usr/bin/env python3
"""libffi 3.4.7 (immortalwrt/packages) breaks its own InstallDev:

    $(CP) $(PKG_BUILD_DIR)/$(GNU_TARGET_NAME)*/fficonfig.h $(1)/usr/include/

libffi 3.4.7 no longer creates a <host-triplet>/fficonfig.h directory, so the
copy fails and the build stops at 'package/feeds/packages/libffi failed to
build'.  Replace the copy with a location-agnostic find (never fatal).
"""
import io
import re
import sys

PATH = sys.argv[1] if len(sys.argv) > 1 else "feeds/packages/libs/libffi/Makefile"

PAT = re.compile(
    r"\t\$\(CP\) \\\n"
    r"\t\t\$\(PKG_BUILD_DIR\)/\$\(GNU_TARGET_NAME\)\*/fficonfig\.h \\\n"
    r"\t\t\$\(1\)/usr/include/"
)

NEW = (
    "\tfind $(PKG_BUILD_DIR) -name fficonfig.h -exec $(CP) {} $(1)/usr/include/ \\; || true"
)


def main() -> int:
    try:
        src = io.open(PATH, encoding="utf-8").read()
    except OSError as exc:
        print("patch-libffi: cannot read %s: %s" % (PATH, exc))
        return 0
    if NEW in src:
        print("patch-libffi: already patched")
        return 0
    out, count = PAT.subn(lambda _m: NEW, src)
    if count == 0:
        print("patch-libffi: pattern not found (feed changed?), leaving as is")
        return 0
    io.open(PATH, "w", encoding="utf-8", newline="\n").write(out)
    print("patch-libffi: patched %d occurrence(s) in %s" % (count, PATH))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
