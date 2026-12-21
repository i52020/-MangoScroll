#!/usr/bin/env python3
"""Validate and embed the existing offline JPEGs. Never download during builds."""
import base64, pathlib, sys, hashlib, urllib.parse, tempfile, subprocess
dest = pathlib.Path("layout/Library/Application Support/MangoScroll/Backgrounds")
count = 33
# Public-domain source pages checked before selection; keep all original IDs immutable.
new_photos = [
    ("Stanton Mountain reflected in Lake McDonald.jpg", "GlacierNPS"),
    ("Iceberg Lake Glacier National Park USA.jpg", "National Park Service"),
    ("Spring Sunset over Glacier National Park (48490364537).jpg", "GlacierNPS"),
    ("Late Winter Light on Chief Mountain (54002745435).jpg", "GlacierNPS"),
    ("El Capitan In Yosemite National Park.jpg", "US federal government"),
]
if "--add-photos" in sys.argv:
    for i in range(1,29):
        if not (dest / f"memo-{i:02}.jpg").is_file():
            raise RuntimeError("Missing original asset: " + str(i))
    credits = dest / "CREDITS.txt"
    credit_text = credits.read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as td:
        for i, (name, author) in enumerate(new_photos,29):
            out = dest / f"memo-{i:02}.jpg"
            file_name = name.replace(" ", "_")
            quoted = urllib.parse.quote(file_name)
            if not out.is_file():
                digest = hashlib.md5(file_name.encode("utf-8")).hexdigest()
                url = f"https://upload.wikimedia.org/wikipedia/commons/{digest[0]}/{digest[:2]}/{quoted}"
                src = pathlib.Path(td) / f"photo-{i}.jpg"
                subprocess.run(["curl","--fail","--location","--retry","5","--retry-delay","10","--retry-all-errors","--max-time","120","--user-agent","MangoScrollBuild/1.0 (https://github.com/i52020/-MangoScroll)",url,"-o",str(src)],check=True)
                subprocess.run(["sips","-s","format","jpeg","-s","formatOptions","75","-Z","800",str(src),"--out",str(out)],check=True)
            if f"memo-{i:02}.jpg —" not in credit_text:
                credit_text += f"memo-{i:02}.jpg — {author}; public domain (see source); resized JPEG; https://commons.wikimedia.org/wiki/File:{quoted}\n"
    credits.write_text(credit_text,encoding="utf-8")
expected = [dest / f"memo-{i+1:02}.jpg" for i in range(count)]
if set(dest.glob("memo-*.jpg")) != set(expected):
    raise RuntimeError("Expected exactly 33 numbered offline photographs")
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
