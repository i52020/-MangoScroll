#!/usr/bin/env python3
"""Validate and embed the existing offline JPEGs. Never download during builds."""
import base64, pathlib
dest = pathlib.Path("layout/Library/Application Support/MangoScroll/Backgrounds")
count = 43
# Preserve all 43 existing offline photographs; no downloads or additions.
expected = [dest / f"memo-{i+1:02}.jpg" for i in range(count)]
if set(dest.glob("memo-*.jpg")) != set(expected):
    raise RuntimeError("Expected exactly 43 numbered offline photographs")
if not (dest / "CREDITS.txt").is_file():
    raise RuntimeError("Missing photo attribution file")
header = ["// Generated from verified local JPEG assets.", "static NSString *MangoMemoPhotoBase64(NSUInteger index){", " switch(index){"]
for i, photo in enumerate(expected):
    raw = photo.read_bytes()
    if len(raw) < 1024 or raw[:2] != b"\xff\xd8" or raw[-2:] != b"\xff\xd9":
        raise RuntimeError(f"Invalid JPEG: {photo}")
    b64 = base64.b64encode(raw).decode("ascii")
    header.append(f" case {i}: return")
    header.extend('  @"'+b64[j:j+96]+'"' for j in range(0,len(b64),96))
    header.append("  ;")
header.extend([" default:return nil;"," }","}"])
pathlib.Path("MangoMemoPhotos.generated.h").write_text("\n".join(header)+"\n",encoding="utf-8")
