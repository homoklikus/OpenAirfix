"""Minimalny parser CcFf (.ccf) do analizy kolizji (Etap 37): materiały z 0x2150–0x2153, meshe, wielokąty,
instancje (CcObject z portal_type/portal_room), pokoje z drzewami static_bsp/portal_bsp (CcBspNode/CcBspNodePoly).
Układ pól według tools/cc_formats/ksy/cc_loaded_scene.ksy. Tylko odczyt."""
import struct, sys

class R:
    def __init__(s, b, o=0, e=None): s.b, s.o, s.e = b, o, len(b) if e is None else e
    def u1(s): v = s.b[s.o]; s.o += 1; return v
    def u4(s): v = struct.unpack_from('<I', s.b, s.o)[0]; s.o += 4; return v
    def s4(s): v = struct.unpack_from('<i', s.b, s.o)[0]; s.o += 4; return v
    def f4(s): v = struct.unpack_from('<f', s.b, s.o)[0]; s.o += 4; return v
    def eof(s): return s.o >= s.e
    def chunk(s):
        t, sz = struct.unpack_from('<HI', s.b, s.o)
        c = (t, R(s.b, s.o + 6, s.o + sz)); s.o += sz; return c

def string(r):  # 0xF020
    n = r.u4(); return r.b[r.o:r.o + n].split(b'\0')[0].decode('latin1')
def name(r):    # 0xF010 -> (prefix, name)
    t1, a = r.chunk(); t2, b = r.chunk(); x, y = string(a), string(b); return y or x
def coord(r):   # 0xF040
    return (r.f4(), r.f4(), r.f4())
def coord_any(c):
    t, r = c
    if t == 0xF040: return coord(r)
    if t == 0xF070: return coord_any(r.chunk())
    raise ValueError(hex(t))

def rot3(c):
    t, r = c
    while t != 0xF050:
        t, r = r.chunk()
    return [coord_any(r.chunk()) for _ in range(3)]

class Scene:
    def __init__(s):
        s.materials = {}; s.meshes = {}; s.objects = {}; s.rooms = []

def parse_bsp_node(r, out, depth=0):
    n = {'children': []}
    if r.u4(): n['children'].append(parse_bsp_node(r.chunk()[1], out, depth + 1))
    else: n['children'].append(None)
    if r.u4(): n['children'].append(parse_bsp_node(r.chunk()[1], out, depth + 1))
    else: n['children'].append(None)
    n['c1'] = coord_any(r.chunk()); n['c2'] = coord_any(r.chunk())
    n['polys'] = []
    while not r.eof():
        t, pr = r.chunk()
        if t != 0xF0C1: continue
        cs = [coord_any(pr.chunk()) for _ in range(5)]
        i1 = pr.u4(); i2 = pr.u4()
        p = {'coords': cs, 'poly': i1, 'obj': i2}
        n['polys'].append(p); out.append(p)
    return n

def parse(path):
    b = open(path, 'rb').read()
    assert b[:4] == b'CcFf'
    S = Scene()
    t, root = R(b, 8).chunk()
    while not root.eof():
        t, r = root.chunk()
        if t == 0x1000:
            r.chunk()  # world
            while not r.eof():
                t2, rr = r.chunk()
                if t2 != 0x1100: continue
                room = {'name': name(rr.chunk()[1]), 'id': rr.u4(), 'static': [], 'portal': [], 'static_trees': [], 'portal_trees': []}
                while not rr.eof():
                    t3, x = rr.chunk()
                    if t3 in (0x1200, 0x1201):
                        key = 'static' if t3 == 0x1200 else 'portal'
                        while not x.eof():
                            t4, nr = x.chunk()
                            if t4 == 0xF0C0: room[key + '_trees'].append(parse_bsp_node(nr, room[key]))
                S.rooms.append(room)
        elif t == 0x2000:
            while not r.eof():
                t2, m = r.chunk()
                if t2 != 0x2100: continue
                mat = {'name': name(m.chunk()[1]), 'id': m.u4(), 'sub': {}}
                while not m.eof():
                    t3, x = m.chunk()
                    if t3 == 0x2110:
                        tt, y = x.chunk()
                        mat['texture'] = name(y) if tt == 0xF010 else string(y)
                    if t3 == 0x2150: mat['sub'][0x2150] = (x.u1(), x.u1(), x.u4())
                    elif t3 == 0x2151: mat['sub'][0x2151] = (x.u1(),)
                    elif t3 == 0x2152: mat['sub'][0x2152] = (x.u4(), x.f4(), x.f4())
                    elif t3 == 0x2153: mat['sub'][0x2153] = (x.u4(), x.f4(), x.f4(), x.f4())
                    elif t3 == 0x2140: mat['sub'][0x2140] = 'colors'
                S.materials[mat['id']] = mat
        elif t == 0x3000:
            while not r.eof():
                t2, m = r.chunk()
                if t2 != 0x3100: continue
                mesh = {'name': name(m.chunk()[1]), 'id': m.u4()}
                m.u1(); m.u1(); mesh['parent'] = m.u4(); mesh['t'] = coord_any(m.chunk()); mesh['scale'] = m.f4()
                mesh['rot'] = rot3(m.chunk())
                mesh['verts'] = []; mesh['polys'] = []
                while not m.eof():
                    t3, x = m.chunk()
                    if t3 == 0x3110: mesh['verts'].append(coord_any(x.chunk()))
                    elif t3 == 0x3120:
                        p = {'v': (x.u4(), x.u4(), x.u4()), 'mat': x.u4(), 'flags': {}}
                        while not x.eof():
                            t4, y = x.chunk()
                            if t4 == 0xF0B2: p['flags']['b3'] = y.u1()
                            elif t4 == 0xF0D0: p['flags']['d0'] = (y.u4(), y.f4(), y.f4())
                        mesh['polys'].append(p)
                S.meshes[mesh['id']] = mesh
        elif t == 0x4000:
            while not r.eof():
                t2, o = r.chunk()
                if t2 != 0x4100: continue
                ob = {'name': name(o.chunk()[1]), 'id': o.u4(), 'mesh': o.u4(), 'room': o.u4(), 'addr': o.u4(),
                      'bool': o.u1(), 'portal_type': o.s4(), 'portal_room': o.u4()}
                ob['pos'] = coord_any(o.chunk()); ob['scale'] = o.f4(); o.chunk()
                ob['sub'] = []
                while not o.eof():
                    t3, x = o.chunk()
                    ob['sub'].append(hex(t3))
                    if t3 in (0xF0B0, 0xF0B1, 0x4500, 0x4501): ob[hex(t3)] = x.u4()
                S.objects[ob['id']] = ob
    return S

if __name__ == '__main__':
    S = parse(sys.argv[1])
    print(len(S.materials), 'materiałów', len(S.meshes), 'meshy', len(S.objects), 'obiektów', len(S.rooms), 'pokoi')
