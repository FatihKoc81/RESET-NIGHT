"""Reassemble the already signed Android test build from the previous public assets."""
import hashlib
import json
import sys
import zlib
from pathlib import Path
from zipfile import ZipFile

old, intro, dest = map(Path, sys.argv[1:])
folder = Path(__file__).parent
base = bytearray(old.read_bytes())
assert hashlib.sha256(base).hexdigest() == "cdbcb4ac7f8584ad70daf9ba65afbd7c1118700708dc054db1fe43735c6ef1cb"

def append_stream(data):
    encoder = zlib.compressobj(6, zlib.DEFLATED, -15)
    base.extend(encoder.compress(data))
    base.extend(encoder.flush())

with ZipFile(old) as apk:
    for name in ["lib/arm64-v8a/libgodot_android.so", "lib/arm64-v8a/libc++_shared.so"]:
        append_stream(apk.read(name))
append_stream(intro.read_bytes())
assert hashlib.sha256(base).hexdigest() == "f3c3ac7fbe5cb8ea1a5666b09fa56960e870482b3f97a853667fe107649d1247"
delta = b"".join(p.read_bytes() for p in sorted(folder.glob("part-*")))
offset = 0
with dest.open("wb") as out:
    for count, start, size in json.loads((folder / "spans.json").read_text()):
        out.write(delta[offset:offset+count])
        out.write(base[start:start+size])
        offset += count
    out.write(delta[offset:])
assert hashlib.sha256(dest.read_bytes()).hexdigest() == "03dbf9dfbc490b380b8f30e35f05f019ba673630fda616c326e31c2816edbeda"
