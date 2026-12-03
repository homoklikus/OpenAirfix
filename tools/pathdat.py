#!/usr/bin/env python3
"""Dekoder path.dat (AfPathRecord, AfEngine 0x10039cf0 Save / 0x10039dc0 Record).
PATH { PPOS: 6×float (pozycja x,y,z; obrót CcAxisRot x,y,z),
       PDAT: wpisy 12 B = 6×int16: Δpoz·32768 (0x1007dfb4), Δobr·65536 (0x1007dfb0) }.
Wpis co 0.1 s czasu gry (konstruktor AfPathRecord(0.1), NfMission::PathRecord 0x10031730).
Save zapisuje pojemność bufora (+0x24), więc ogon może zawierać niezainicjowane bajty — parametr --n."""
import struct, sys, argparse, json
ap = argparse.ArgumentParser(); ap.add_argument('plik'); ap.add_argument('--n', type=int, default=0)
ap.add_argument('--json', action='store_true'); a = ap.parse_args()
d = open(a.plik, 'rb').read()
assert d[:4] == b'PATH'
i = 8; ch = {}
while i < len(d):
    t, n = d[i:i+4], struct.unpack_from('<I', d, i+4)[0]; ch[t] = d[i+8:i+8+n]; i += 8 + n
p = list(struct.unpack('<6f', ch[b'PPOS']))
raw = ch[b'PDAT']; cnt = len(raw) // 12 if not a.n else a.n
out = [dict(t=0.0, x=p[0], y=p[1], z=p[2], rx=p[3], ry=p[4], rz=p[5])]
for k in range(cnt):
    q = struct.unpack_from('<6h', raw, 12*k)
    for j in range(3): p[j] += q[j] / 32768.0
    for j in range(3): p[3+j] += q[3+j] / 65536.0
    out.append(dict(t=round(0.1*(k+1), 1), x=p[0], y=p[1], z=p[2], rx=p[3], ry=p[4], rz=p[5]))
if a.json: print(json.dumps(out, indent=0))
else:
    print(f'# wpisów {cnt}, bajtów PDAT {len(raw)} (reszta {len(raw)-12*cnt})')
    for r in out: print(f"{r['t']:5.1f} {r['x']:8.3f} {r['y']:8.3f} {r['z']:8.3f}  {r['rx']:7.3f} {r['ry']:7.3f} {r['rz']:7.3f}")
