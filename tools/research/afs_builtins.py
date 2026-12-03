# Badawczy: tabela funkcji wbudowanych AFS z kodu maszynowego AfEngine.dll
# (AfFunctionCall::SetupAfFunctions / SetupAfServerFunctions). Tylko odczyt pliku.
import sys, struct, json, re
import capstone
dll = sys.argv[1]
b = open(dll, 'rb').read()
pe = struct.unpack_from('<I', b, 0x3c)[0]
nsec = struct.unpack_from('<H', b, pe + 6)[0]; optsz = struct.unpack_from('<H', b, pe + 20)[0]
opt = pe + 24; base = struct.unpack_from('<I', b, opt + 28)[0]
secs = []
for i in range(nsec):
    o = opt + optsz + i * 40
    vsz, va, rsz, rp = struct.unpack_from('<IIII', b, o + 8)
    secs.append((va, max(vsz, rsz), rp))
def off(va):
    rva = va - base
    for s_va, sz, rp in secs:
        if s_va <= rva < s_va + sz: return rva - s_va + rp
def cstr(va):
    o = off(va); return b[o:b.index(b'\0', o)].decode('latin1') if o is not None else None
NEWFT = base + 0x68310; ADDP = base + 0x699c0
TYPES = {2: 'int', 3: 'float', 4: 'string', 5: 'vector', 6: 'trigger'}
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_32)
out = {}
for fname, rva in [('client', 0x683f0), ('server', 0x686c0)]:
    o = off(base + rva)
    pushes = []; cur = None; funcs = []; regs = {}
    def val(op):
        if op.startswith('0x'): return int(op, 16)
        if op.isdigit(): return int(op)
        return regs.get(op, op)
    for ins in md.disasm(b[o:o + 0x2000], base + rva):
        if ins.mnemonic == 'mov' and not ins.op_str.startswith('dword ptr'):
            dst, src = ins.op_str.split(', ')
            if not src.startswith('dword'): regs[dst] = val(src)
        if ins.mnemonic == 'xor':
            a, c = ins.op_str.split(', ')
            if a == c: regs[a] = 0
        if ins.mnemonic == 'push':
            pushes.append(val(ins.op_str))
        elif ins.mnemonic == 'call':
            tgt = int(ins.op_str, 16) if ins.op_str.startswith('0x') else None
            if tgt == NEWFT:
                name, fid = pushes[-1], pushes[-2]
                cur = {'name': cstr(name), 'id': fid, 'params': [], 'returns': 'void'}
                funcs.append(cur)
            elif tgt == ADDP and cur is not None:
                pname, ptype = pushes[-1], pushes[-2]
                cur['params'].append({'name': cstr(pname), 'type': TYPES.get(ptype, ptype)})
            pushes = []
            regs.pop('eax', None); regs.pop('ecx', None); regs.pop('edx', None)
        elif ins.mnemonic == 'mov' and re.match(r'dword ptr \[\w+ \+ 0xc\], ', ins.op_str) and cur is not None:
            v = val(ins.op_str.split(', ')[1]); cur['returns'] = TYPES.get(v, str(v))
        elif ins.mnemonic == 'ret':
            break
    out[fname] = funcs
json.dump(out, open(sys.argv[2], 'w'), indent=1)
allf = {f['name']: f for t in out.values() for f in t}
print('client', len(out['client']), 'server', len(out['server']), 'unikalnych', len(allf))
for f in sorted(allf.values(), key=lambda f: f['id']):
    print(f"{f['id']:3d} {f['returns']:7s} {f['name']}(" + ', '.join(f"{p['type']} {p['name']}" for p in f['params']) + ')')
