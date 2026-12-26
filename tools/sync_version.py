#!/usr/bin/env python3
"""Generate all package-version consumers from control. No photo assets touched."""
import argparse
import pathlib
import plistlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]

def version():
    rows = re.findall(r"^Version:\s*([^\s]+)\s*$", (ROOT / "control").read_text(), re.M)
    if len(rows) != 1 or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", rows[0]):
        raise ValueError("control must contain exactly one numeric major.minor.patch Version")
    return rows[0]

def write_if_changed(path, data):
    if not path.exists() or path.read_bytes() != data:
        path.write_bytes(data)

def prepare(v):
    runtime = [ROOT / "Tweak.xm", ROOT / "prefs/Controller.m", *ROOT.glob("Mango*.h")]
    for path in runtime:
        if path.name == "MangoVersion.generated.h":
            continue
        if re.search(r'@"[^"\n]*\b2\.0\.\d+\b', path.read_text()):
            raise ValueError(f"hardcoded runtime version in {path.name}")
    write_if_changed(ROOT / "MangoVersion.generated.h",
        f'#pragma once\n#define MANGO_VERSION @"{v}"\n'.encode())
    post = ROOT / "layout/DEBIAN/postinst"
    data, count = re.subn(r"^MANGO_PACKAGE_VERSION='[^']*'$", f"MANGO_PACKAGE_VERSION='{v}'", post.read_text(), flags=re.M)
    if count != 1:
        raise ValueError("postinst version template missing or duplicated")
    write_if_changed(post, data.encode())
    info = ROOT / "prefs/Resources/Info.plist"
    metadata = plistlib.loads(info.read_bytes())
    metadata["CFBundleVersion"] = metadata["CFBundleShortVersionString"] = v
    write_if_changed(info, plistlib.dumps(metadata, sort_keys=False))

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prepare", action="store_true")
    args = parser.parse_args()
    try:
        v = version()
        if args.prepare:
            prepare(v)
        print(v)
    except (OSError, ValueError, plistlib.InvalidFileException) as e:
        print(f"Mango version gate: {e}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
