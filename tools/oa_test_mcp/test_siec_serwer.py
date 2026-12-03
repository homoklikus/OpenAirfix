#!/usr/bin/env python3
# Test siec_serwer (Etap 194): Challenge → Accepted/PlayerID, przesyłanie pliku z reguly3.json, Ping tylko przy bezczynności i tylko po Connect (0.4.5).
# Użycie: python3 test_siec_serwer.py <binarka oa_test_mcp> <katalog projektu>
import subprocess, json, socket, time, struct, sys
binp, proj = sys.argv[1], sys.argv[2]
p = subprocess.Popen([binp, '--project', proj], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
i = 0
def call(name, args):
    global i; i += 1
    p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": i, "method": "tools/call", "params": {"name": name, "arguments": args}}) + "\n"); p.stdin.flush()
    return json.loads(json.loads(p.stdout.readline())["result"]["content"][0]["text"])
p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}}) + "\n"); p.stdin.flush(); p.stdout.readline()
call("siec_serwer", {"akcja": "start", "port": 19456, "reguly_plik": "work/pomiary/etap194/reguly3.json"})
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(0.05)
A = ("127.0.0.1", 19456); num = [0]; seen = set(); pings = []
def rel(t, data): s.sendto(struct.pack('<IIB', t, num[0], 1) + data, A); num[0] += 1
def recv(dur=0.3):
    res = []; t0 = time.time()
    while time.time() - t0 < dur:
        try: m = s.recv(4000)
        except Exception: continue
        if m[:4] == b'\x04\x00\x00\x10': pings.append(time.time()); continue
        if m[:4] == b'\x03\x00\x00\x10': continue
        if m[8]:
            s.sendto(b'\x03\x00\x00\x10' + m[4:8] + b'\x00', A)
            if m[4:8] in seen: continue
            seen.add(m[4:8])
        res.append(m)
    return res
ok = 0; n = 0
def check(c, msg):
    global ok, n; n += 1; ok += bool(c); print(('OK ' if c else 'BŁĄD ') + msg)
# 0.4.5: gniazdo „listy serwerów” — tylko zapytanie 0x20000002, bez Connect; nie może dostawać Ping
q = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); q.settimeout(0.05); q.sendto(struct.pack('<IIB', 0x20000002, 0, 0), A)
rel(0x20000001, b''); m = recv()
check([x[:4] for x in m] == [b'\x02\x00\x00\x30', b'\x04\x00\x00\x30'], 'Accepted + PlayerID')
req = struct.pack('<II', 0x206e626e, 1) + b'\0' + b'Game\\Missions\\Levels\\A_Clean_Fight.level'.ljust(0x8c - 9, b'\0')
pings.clear(); rel(0x20000003, req); m = recv()
check(len(m) == 1 and m[0][:4] == b'\x05\x00\x00\x30', '0x30000005')
got = b''
for k in range(6):
    rel(0x20000004, struct.pack('<I', 1))
    for x in recv(0.15):
        if x[:4] == b'\x06\x00\x00\x30': got += x[13:]
d = open(proj + '/work/extracted/Resource/User/Save/Levels/A_Clean_Fight.level', 'rb').read()
check(got == d, 'plik zgodny (%d B)' % len(got))
check(not pings, 'brak Ping w trakcie wymiany')
recv(1.6)
check(len(pings) >= 1, 'Ping po 1 s bezczynności (%d)' % len(pings))
qp = 0
while True:
    try: qm = q.recv(4000)
    except Exception: break
    qp += qm[:4] == b'\x04\x00\x00\x10'
check(qp == 0, 'brak Ping do gniazda listy serwerów (%d)' % qp)
# 0.4.3: odpowiedź z kilku komunikatów pewnych (MISSION_REQ → 2 × CONSOLE_VAR + MISSION_SET) idzie po jednym
ev = struct.pack('<IBIII', 17, 1, 0x46, 0, 0xff000000)
rel(0x20000000, ev)
first = []; t0 = time.time()
while time.time() - t0 < 0.3:
    try: m = s.recv(4000)
    except Exception: continue
    if m[:4] == b'\x00\x00\x00\x30': first.append(m)
check(len(first) == 1, 'bez Verified tylko pierwszy komunikat rzutu (%d)' % len(first))
s.sendto(b'\x03\x00\x00\x10' + first[0][4:8] + b'\x00', A) if first else None
seen.add(first[0][4:8]) if first else None
rest = [m for m in recv(0.5) if m[:4] == b'\x00\x00\x00\x30']
check(len(rest) == 2 and rest[-1][14] == 0x47, 'po Verified kolejne: CONSOLE_VAR i MISSION_SET (%d)' % len(rest))
call("siec_serwer", {"akcja": "stop"}); p.kill()
print('%d/%d' % (ok, n)); sys.exit(0 if ok == n else 1)
