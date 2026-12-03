#!/usr/bin/env python3
"""OpenAirfix - czytnik archiwów UDSP (*.up) z Airfix Dogfighter.

Format ustalony empirycznie (Etap 0), patrz docs/FILE_FORMATS.md.

Użycie:
  udsp.py list    ARCHIWUM.up              # lista plików (TSV)
  udsp.py extract ARCHIWUM.up KATALOG_WY   # rozpakowanie (archiwum tylko czytane)
"""
import struct, sys, os

def _cstr(b, o):
    return b[o:b.index(b'\0', o)].decode('latin1')

def decompress(b, usize):
    """Kompresja RLE/literal (flaga=1 w tabeli plików).
    0x66 N <N bajtów>  - literały
    0x67 N <N bajtów>  - literały (ostatni blok)
    0x65 N <4 bajty>   - N bajtów wypełnionych 4-bajtowym wzorcem"""
    out = bytearray(); p = 0
    while p < len(b):
        op, n = b[p], b[p + 1]
        if op in (0x66, 0x67):
            out += b[p + 2:p + 2 + n]; p += 2 + n
        elif op == 0x65:
            v = b[p + 2:p + 6]; out += (v * (n // 4 + 1))[:n]; p += 6
        else:
            raise ValueError(f'nieznany opkod {op:#x} @ {p}')
    if len(out) != usize:
        raise ValueError(f'rozmiar {len(out)} != {usize}')
    return bytes(out)

class UdsArchive:
    def __init__(self, path):
        self.path = path
        with open(path, 'rb') as f:
            self.data = f.read()
        d = self.data
        magic, ver = struct.unpack_from('<4sI', d, 0)
        if magic != b'UDSP':
            raise ValueError('to nie jest archiwum UDSP')
        self.version = ver
        dsz, doff, nsz, noff, fsz, foff = struct.unpack_from('<6I', d, 8)
        names = d[noff:noff + nsz]
        files = {}
        for i in range(fsz // 24):
            files[i * 24] = struct.unpack_from('<6I', d, foff + i * 24)
        self.entries = []   # (ścieżka, flaga, rozmiar, rozmiar_spak, offset)
        seen = set()
        for i in range(dsz // 24):
            _h, nameoff, _a, _b, count, fbyte = struct.unpack_from('<6I', d, doff + i * 24)
            dname = _cstr(names, nameoff) if nameoff < nsz else ''
            for k in range(count):
                fo = fbyte + k * 24
                _fh, fn, flag, usize, csize, off = files[fo]
                seen.add(fo)
                path = (dname + '\\' if dname else '') + _cstr(names, fn)
                self.entries.append((path, flag, usize, csize, off))
        self.orphans = len(files) - len(seen)

    def read(self, entry):
        path, flag, usize, csize, off = entry
        raw = self.data[off:off + csize]
        return decompress(raw, usize) if flag == 1 else raw

def main():
    if len(sys.argv) < 3:
        print(__doc__); sys.exit(1)
    cmd, arc = sys.argv[1], sys.argv[2]
    a = UdsArchive(arc)
    if cmd == 'list':
        for p, fl, us, cs, off in a.entries:
            print(f'{p}\t{fl}\t{us}\t{cs}\t{off}')
        print(f'# plików: {len(a.entries)}, osieroconych wpisów: {a.orphans}', file=sys.stderr)
    elif cmd == 'extract':
        outdir = sys.argv[3]
        for e in a.entries:
            dst = os.path.join(outdir, *e[0].split('\\'))
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, 'wb') as f:
                f.write(a.read(e))
        print(f'rozpakowano {len(a.entries)} plików do {outdir}')
    else:
        print(__doc__); sys.exit(1)

if __name__ == '__main__':
    main()
