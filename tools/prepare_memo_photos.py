#!/usr/bin/env python3
"""Validate and embed the existing offline JPEGs. Never download during builds."""
import base64, pathlib, sys, hashlib, urllib.parse, tempfile, subprocess
dest = pathlib.Path("layout/Library/Application Support/MangoScroll/Backgrounds")
count = 43
# Public-domain source pages checked before selection; keep all original IDs immutable.
new_photos = [
    ("Farmhouse sunset.jpg", "Swathi sri srinivasa raghavan"),
    ("The Secret Garden at Weir Farm National Historical Park. (fd112e84-0f4c-4e06-addb-65278d876e53).JPG", "NPS"),
    ("Sunset over the Farm Fields.jpg", "See Commons source page"),
    ("Morning in Cades Cove (e758b063-1dd8-b71c-07a5-32486c045d19).jpg", "NPS"),
    ("Cades Cove meadow, June 2018--Warren Bielenberg (46370752634).jpg", "Warren Bielenberg, NPS"),
]
if "--add-photos" in sys.argv:
    for i in range(1,39):
        if not (dest / f"memo-{i:02}.jpg").is_file():
            raise RuntimeError("Missing original asset: " + str(i))
    credits = dest / "CREDITS.txt"
    credit_text = credits.read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as td:
        for i, (name, author) in enumerate(new_photos,39):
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
