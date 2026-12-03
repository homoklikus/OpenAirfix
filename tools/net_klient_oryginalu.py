#!/usr/bin/env python3
# Etap 194: klient udający klienta oryginału (sekwencja nagrana w work/pomiary/etap194/proba3: Query, Challenge,
# EVENT_TYPE_REQID × N, TYPE_SET z id od serwera, NAME_SET, 0x15, PLAYER_REQ, MISSION_REQ, prośba o plik poziomu,
# potwierdzenia 0x20000004) wobec serwera portu. Sprawdza odpowiedzi bajt po bajcie tam, gdzie znamy oryginał.
# Użycie: net_klient_oryginalu.py host port plik_poziomu [typy…]
import socket, struct, sys, time
host, port, lvl = sys.argv[1], int(sys.argv[2]), sys.argv[3]
types = sys.argv[4:] or ["WuSubU995", "WpMGun", "AcHurricane", "AcSpitfire"]
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(0.05)
A = (host, port); num = [0]; seen = set(); err = [0]; pings = [0]
def ok(c, m):
    print(("OK    " if c else "BŁĄD  ") + m); err[0] += (not c)
def rel(t, data=b''):
    s.sendto(struct.pack('<IIB', t, num[0], 1) + data, A); num[0] += 1
def ev(code, tgt, extra=b''):
    return struct.pack('<IBIII', 17 + len(extra), 1, code, 0, tgt) + extra
def s64(t): return t.encode().ljust(64, b'\0')
def recv(dur=0.5, until=None):
    res = []; t0 = time.time()
    while time.time() - t0 < dur:
        try: m, _ = s.recvfrom(4000)
        except Exception: continue
        t = struct.unpack_from('<I', m)[0]
        if t == 0x10000004:
            pings[0] += 1; s.sendto(struct.pack('<IIB', 0x10000005, 0, 0), A); continue
        if t == 0x10000003: continue
        if m[8]:
            s.sendto(struct.pack('<IIB', 0x10000003, struct.unpack_from('<I', m, 4)[0], 0), A)
            if m[4:8] in seen: continue
            seen.add(m[4:8])
        res.append(m)
        if until and until(res): break
    return res
def events(msgs):
    out = []
    for m in msgs:
        if struct.unpack_from('<I', m)[0] != 0x30000000: continue
        d = m[9:]; o = 0
        while o + 17 <= len(d):
            sz, r, code, snd, tgt = struct.unpack_from('<IBIII', d, o)
            if sz < 17: break
            out.append((code, tgt, d[o + 17:o + sz])); o += sz
    return out
# lista serwerów: Query → NetServerInfo bez pola długości
s.sendto(struct.pack('<IIB', 0x20000002, 0, 0), A)
m = recv(1.0, lambda r: True)
ok(len(m) == 1 and m[0][:9] == bytes.fromhex('010000300000000000') and len(m[0]) == 9 + 0x9d and m[0][9] == 0x6e, 'NetServerInfo: 0x9d B bez pola długości, wersja 0x6e')
rel(0x20000001)
m = recv(1.0, lambda r: len(r) >= 2)
ok([x[:4] for x in m[:2]] == [bytes.fromhex('02000030'), bytes.fromhex('04000030')], 'Challenge → Accepted, PlayerID')
ids = {}
for t in types:
    rel(0x20000000, ev(0x2d, 0xfb000000, s64(t)))
    e = events(recv(1.0, lambda r: len(events(r)) >= 1))
    good = len(e) == 1 and e[0][0] == 0x2e and e[0][1] == 0xfb000000 and len(e[0][2]) == 68 and e[0][2][:64] == s64(t)
    ids[t] = struct.unpack_from('<I', e[0][2], 64)[0] if good else 0
ok(len(ids) == len(types) and all(ids.values()) and len(set(ids.values())) == len(ids), 'REQID → SETID (0x2e → 0xfb000000, nazwa + id), id różne: %s' % ids)
rel(0x20000000, ev(0x2d, 0xfb000000, s64(types[0])))
e = events(recv(1.0, lambda r: len(events(r)) >= 1))
ok(len(e) == 1 and struct.unpack_from('<I', e[0][2], 64)[0] == ids[types[0]], 'ponowne REQID — ten sam id')
tp = 'AcHurricane' if 'AcHurricane' in ids else types[0]
rel(0x20000000, ev(0x11, 3 << 24, s64(tp) + struct.pack('<I', ids[tp])))
rel(0x20000000, ev(0x13, 3 << 24, s64('pilot')))
rel(0x20000000, ev(0x15, 3 << 24, struct.pack('<I', 2)))
rel(0x20000000, ev(0x0b, 0xfd000000))
e = events(recv(1.5))
codes = [x[0] for x in e]
ok(codes[:2] == [0x0d, 0x0e] and e[0][1] == 0xff000000 and e[1][2] == struct.pack('<III', 0, 1, 0), 'PLAYER_REQ → 0x0d (→ 0xff000000), PLAYER_CREATE gracza 1 jak serwer oryginału')
rel(0x20000000, ev(0x46, 0xff000000))
e = events(recv(1.0, lambda r: 0x47 in [x[0] for x in events(r)]))
cv = [x[2].split(b'\0')[0].decode() for x in e if x[0] == 0x09]
ms = [x[2].split(b'\0')[0].decode() for x in e if x[0] == 0x47]
lv = open(lvl, 'rb').read(); i = lv.find(b'GCCS'); ck = struct.unpack_from('<I', lv, i + 8)[0]
ok(('nl_checksum %d' % ck) in cv and any(c.startswith('netlevel ') for c in cv), 'MISSION_REQ → netlevel, nl_checksum %d: %s' % (ck, cv))
ok(ms == ['Dogfight'], 'MISSION_SET „Dogfight” (nazwa trybu, Game\\Modes)')
req = struct.pack('<II', 0x206e626e, 1) + b'\0' + b'Game\\Missions\\Levels\\A_Clean_Fight.level'.ljust(0x8c - 9, b'\0')
pings[0] = 0
rel(0x20000003, req)
m = recv(1.0, lambda r: any(x[:4] == bytes.fromhex('05000030') for x in r))
inf = [x for x in m if x[:4] == bytes.fromhex('05000030')]
ok(len(inf) == 1 and len(inf[0]) == 9 + 0x18 and struct.unpack_from('<I', inf[0], 9)[0] == 1 and struct.unpack_from('<I', inf[0], 9 + 12)[0] == len(lv), '0x30000005: 0x18 B, id klienta, rozmiar %d' % len(lv))
sid = struct.unpack_from('<I', inf[0], 13)[0] if inf else 0
got = b''; end = False
for k in range(20):
    rel(0x20000004, struct.pack('<I', sid))
    for x in recv(0.3, lambda r: any(y[:4] in (bytes.fromhex('06000030'), bytes.fromhex('07000030')) for y in r)):
        if x[:4] == bytes.fromhex('06000030') and struct.unpack_from('<I', x, 9)[0] == sid: got += x[13:]
        if x[:4] == bytes.fromhex('07000030'): end = True
    if end: break
ok(got == lv and end, 'plik poziomu: kawałki 0x30000006 ≤ 0x320 B, koniec 0x30000007, bajty zgodne (%d B)' % len(got))
ok(pings[0] == 0, 'brak Ping w trakcie przesyłania')
tail = recv(2.0)
ok(pings[0] >= 1 or len(tail) >= 1, 'połączenie nie milknie po przesłaniu (Ping przy bezczynności: %d, inne: %d)' % (pings[0], len(tail)))
s.sendto(struct.pack('<IIB', 0x10000002, 0, 0), A)
print('WYNIK: %d błędów' % err[0]); sys.exit(1 if err[0] else 0)
