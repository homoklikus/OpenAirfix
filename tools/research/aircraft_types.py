#!/usr/bin/env python3
"""Badawczy ekstraktor parametrów samolotów z Game/Types/AirCraft.type.

Czyta (tylko do odczytu) wtyczkę typów AirCraft.type, odnajduje w funkcji
eksportowanej `typeCreate` wywołania konstruktora AirCraftType i odtwarza
argumenty z sekwencji instrukcji `push imm32`. Wynik: JSON/Markdown z surowymi
argumentami, polami obiektu i statystykami GUI (GetVehicleStat).

Wymaga: Capstone (PYTHONPATH). Nie jest zależnością runtime projektu.
Użycie: aircraft_types.py <AirCraft.type> <out_dir>
"""
import json, os, struct, sys
import capstone

CTOR = 0x100017f0  # AirCraftType::AirCraftType (adres w AirCraft.type, ImageBase 0x10000000)

def load(path):
    f = open(path, 'rb').read()
    pe = struct.unpack_from('<I', f, 0x3c)[0]
    nsec = struct.unpack_from('<H', f, pe + 6)[0]
    opt = struct.unpack_from('<H', f, pe + 20)[0]
    base = struct.unpack_from('<I', f, pe + 24 + 28)[0]
    secs, o = [], pe + 24 + opt
    for _ in range(nsec):
        vs, va, rs, ro = struct.unpack_from('<IIII', f, o + 8)
        secs.append((va, vs, ro, rs)); o += 40
    def off(v):
        r = v - base
        for va, vs, ro, rs in secs:
            if va <= r < va + max(vs, rs):
                return ro + r - va
        raise ValueError(hex(v))
    exp_rva = struct.unpack_from('<I', f, pe + 24 + 96)[0]
    return f, base, off, exp_rva

def exports(f, base, off, exp_rva):
    d = off(base + exp_rva)
    n_names, rva_funcs, rva_names, rva_ords = struct.unpack_from('<IIII', f, d + 24)[0], *struct.unpack_from('<III', f, d + 28)
    res = {}
    for i in range(n_names):
        nm_rva = struct.unpack_from('<I', f, off(base + rva_names) + 4 * i)[0]
        nm = f[off(base + nm_rva):].split(b'\0', 1)[0].decode()
        ordi = struct.unpack_from('<H', f, off(base + rva_ords) + 2 * i)[0]
        res[nm] = base + struct.unpack_from('<I', f, off(base + rva_funcs) + 4 * ordi)[0]
    return res

def cstr(f, off, va):
    return f[off(va):].split(b'\0', 1)[0].decode('latin-1')

def fl(u):
    return struct.unpack('<f', struct.pack('<I', u))[0]

def ladder(v, t, out):
    for lim, val in zip(t, out):
        if v <= lim:
            return val
    return out[-1]

def main():
    src, out_dir = sys.argv[1], sys.argv[2]
    f, base, off, exp_rva = load(src)
    ex = exports(f, base, off, exp_rva)
    start = ex['typeCreate']
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_32)
    pushes, rows = [], []
    for ins in md.disasm(f[off(start):off(start) + 0x1000], start):
        if ins.mnemonic == 'push':
            try:
                pushes.append(int(ins.op_str, 16))
            except ValueError:
                pushes.append(None)
        elif ins.mnemonic == 'call' and ins.op_str == hex(CTOR):
            a = list(reversed(pushes[-12:]))  # a[0]=db, a[1]=name, a[2..11]=args 3..12
            name = cstr(f, off, a[1])
            p = a[2:]
            row = {
                'type': name,
                'args_raw': [hex(x) for x in p],
                'scale_e0': fl(p[0]),
                'speed_pct': fl(p[1]), 'control_pct': fl(p[2]),
                'mass_70': fl(p[3]), 'health_48': fl(p[4]), 'fuel_6c': fl(p[5]),
                'arg9_unused': fl(p[6]), 'team_e4': p[7],
                'field_e8': fl(p[8]), 'field_ec': fl(p[9]),
            }
            # GetVehicleStat (0x10001cb0) — progi odczytane z kodu
            row['gui_stat'] = {
                'speed': ladder(row['speed_pct'], (75, 90, 115), (0.25, 0.5, 0.75, 1.0)),
                'control': ladder(row['control_pct'], (75, 90, 115), (0.25, 0.5, 0.75, 1.0)),
                'armour': ladder(row['health_48'], (75, 100, 150), (0.25, 0.5, 0.75, 1.0)),
                'fuel': ladder(row['fuel_6c'], (75, 100, 150), (0.25, 0.5, 0.75, 1.0)),
            }
            # GuiPlaneInfo::ShowAircraft: paski = clamp(int(stat*4), 1, 4)
            row['gui_bars'] = {k: max(1, min(4, int(v * 4))) for k, v in row['gui_stat'].items()}
            rows.append(row)
            pushes = []
        elif ins.mnemonic == 'ret':
            break
    os.makedirs(out_dir, exist_ok=True)
    json.dump({'source': os.path.basename(src), 'typeCreate': hex(start), 'aircraft': rows},
              open(os.path.join(out_dir, 'aircraft_types.json'), 'w'), indent=2)
    with open(os.path.join(out_dir, 'aircraft_types.md'), 'w') as m:
        m.write('| Typ | e0 | speed% | control% | masa(+0x70) | zdrowie(+0x48) | paliwo(+0x6c) | arg9 | team | +0xe8 | +0xec | paski S/C/F/A |\n')
        m.write('|---|---|---|---|---|---|---|---|---|---|---|---|\n')
        for r in rows:
            b = r['gui_bars']
            m.write(f"| {r['type']} | {r['scale_e0']:g} | {r['speed_pct']:g} | {r['control_pct']:g} | {r['mass_70']:g} | "
                    f"{r['health_48']:g} | {r['fuel_6c']:g} | {r['arg9_unused']:g} | {r['team_e4']} | "
                    f"{r['field_e8']:.4f} | {r['field_ec']:.4f} | {b['speed']}/{b['control']}/{b['fuel']}/{b['armour']} |\n")
    print(f'{len(rows)} typów samolotów')

if __name__ == '__main__':
    main()
