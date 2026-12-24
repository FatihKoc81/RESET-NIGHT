"""Restore a signed universal test package from its public inputs. No signing credentials are used."""
import hashlib
import json
import sys
import zlib
from pathlib import Path
from zipfile import ZipFile

old,template,dest = map(Path,sys.argv[1:])
folder = Path(__file__).parent
base = bytearray(old.read_bytes())
assert hashlib.sha256(base).hexdigest() == '03dbf9dfbc490b380b8f30e35f05f019ba673630fda616c326e31c2816edbeda'
assert hashlib.sha256(template.read_bytes()).hexdigest() == 'e91ef7e517e73aec1ddcc4c455c5fd53de1837c240a7c520ac438b73874b54c1'
with ZipFile(template) as apk:
    for name in ['lib/x86_64/libgodot_android.so','lib/x86_64/libc++_shared.so']:
        encoder = zlib.compressobj(6,zlib.DEFLATED,-15)
        base.extend(encoder.compress(apk.read(name)))
        base.extend(encoder.flush())
if dest.name == 'universal-seed.bin':
    dest.write_bytes(base)
    sys.exit(0)
delta = b''.join(p.read_bytes() for p in sorted(folder.glob('part-*')))
offset = 0
with dest.open('wb') as out:
    for count,start,size in json.loads((folder/'spans.json').read_text()):
        out.write(delta[offset:offset+count])
        out.write(base[start:start+size])
        offset += count
    out.write(delta[offset:])
