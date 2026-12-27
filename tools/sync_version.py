#!/usr/bin/env python3
"""Generate all package-version consumers from control. No photo assets touched."""
import argparse
import os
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

def diagnostic_version():
    raw = (ROOT / "diagnostic.version").read_text().strip()
    if not re.fullmatch(r"[1-9][0-9]{0,8}", raw):
        raise ValueError("diagnostic.version must be a positive independent integer")
    return f"D{int(raw):03d}"

def build_identity():
    run = os.environ.get("GITHUB_RUN_NUMBER", "local")
    sha = os.environ.get("GITHUB_SHA", "local")
    if not re.fullmatch(r"(?:[0-9]+|local)", run) or not re.fullmatch(r"(?:[0-9a-f]{40}|local)", sha):
        raise ValueError("invalid build identity")
    return run, sha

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
    diag = diagnostic_version()
    run, sha = build_identity()
    write_if_changed(ROOT / "MangoVersion.generated.h",
        (f'#pragma once\n#define MANGO_VERSION @"{v}"\n'
         f'#define MANGO_DIAGNOSTIC_VERSION @"{diag}"\n'
         f'#define MANGO_BUILD_NUMBER @"{run}"\n'
         f'#define MANGO_BUILD_SHA @"{sha}"\n').encode())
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
    parser.add_argument("--diagnostic", action="store_true")
    args = parser.parse_args()
    try:
        v = version()
        if args.prepare:
            prepare(v)
        print(diagnostic_version() if args.diagnostic else v)
    except (OSError, ValueError, plistlib.InvalidFileException) as e:
        print(f"Mango version gate: {e}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
