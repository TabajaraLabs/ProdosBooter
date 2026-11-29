"""prodosvol.py - volume ProDOS em memoria (para o simulador do PRODBOOT).
Le e grava a estrutura de verdade: diretorios, bitmap, seedling/sapling/tree.
Assim as chamadas de arquivo do MLI e as de bloco (READ/WRITE_BLOCK) veem o
mesmo disco, e o resultado pode ser conferido pelo AppleCommander."""

E = 0x27


class ProErr(Exception):
    def __init__(self, code): self.code = code


def w16(b, o, v): b[o] = v & 255; b[o + 1] = (v >> 8) & 255
def r16(b, o): return b[o] | b[o + 1] << 8


class ProVol:
    def __init__(self, data, unit, wp=False):
        self.d = bytearray(data)
        self.unit, self.wp = unit, wp
        h = self.blk(2)
        self.name = bytes(h[5:5 + (h[4] & 15)]).decode()
        self.total = r16(h, 0x29)
        self.bmptr = r16(h, 0x27)

    # ---- blocos ----
    def blk(self, n): return self.d[n * 512:(n + 1) * 512]
    def setblk(self, n, b):
        assert len(b) == 512
        self.d[n * 512:(n + 1) * 512] = b

    # ---- bitmap ----
    def _bm(self, b):
        return self.bmptr * 512 + b // 8, 0x80 >> (b % 8)
    def isfree(self, b):
        o, m = self._bm(b); return bool(self.d[o] & m)
    def setused(self, b):
        o, m = self._bm(b); self.d[o] &= ~m & 255
    def setfree(self, b):
        o, m = self._bm(b); self.d[o] |= m
    def alloc(self):
        for b in range(self.total):
            if self.isfree(b):
                self.setused(b); return b
        raise ProErr(0x48)
    def nfree(self): return sum(self.isfree(b) for b in range(self.total))

    # ---- diretorios ----
    def dir_blocks(self, key):
        out = []
        while key:
            out.append(key); key = r16(self.blk(key), 2)
        return out
    def entries(self, key):
        """(bloco, offset) das entradas ativas e livres; pula o cabecalho"""
        res = []
        for i, b in enumerate(self.dir_blocks(key)):
            for k in range(13):
                if i == 0 and k == 0: continue
                res.append((b, 4 + k * E))
        return res
    def ent(self, b, o): return self.d[b * 512 + o:b * 512 + o + E]
    def setent(self, b, o, e): self.d[b * 512 + o:b * 512 + o + E] = e

    def split(self, path):
        p = [x for x in path.upper().split('/') if x]
        if not p or p[0] != self.name: raise ProErr(0x45)
        return p[1:]

    def lookup(self, path):
        """-> (dirkey, bloco, offset) da entrada, ou dirkey/None"""
        comps = self.split(path)
        key = 2
        if not comps: return (None, None, None)          # o proprio volume
        for i, c in enumerate(comps):
            found = None
            for b, o in self.entries(key):
                e = self.ent(b, o)
                if e[0] >> 4 and bytes(e[1:1 + (e[0] & 15)]).decode() == c:
                    found = (b, o); break
            if not found:
                if i < len(comps) - 1: raise ProErr(0x44)
                return (key, None, None)
            if i < len(comps) - 1:
                e = self.ent(*found)
                if e[0] >> 4 != 0xD: raise ProErr(0x44)
                key = r16(e, 0x11)
            else:
                return (key, found[0], found[1])

    # ---- dados de arquivo ----
    def read_data(self, e):
        st, key, eof = e[0] >> 4, r16(e, 0x11), e[0x15] | e[0x16] << 8 | e[0x17] << 16
        def idx(b):
            x = self.blk(b); return [x[i] | x[256 + i] << 8 for i in range(256)]
        if st == 1: data = bytes(self.blk(key))
        elif st == 2: data = b''.join(bytes(self.blk(p)) if p else bytes(512) for p in idx(key))
        elif st == 3:
            data = b''
            for m in idx(key)[:128]:
                data += b''.join(bytes(self.blk(p)) if p else bytes(512)
                                 for p in (idx(m) if m else [0] * 256))
        elif st == 0xD:
            data = b''.join(bytes(self.blk(b)) for b in self.dir_blocks(key))
        else: raise ProErr(0x4A)
        return data[:eof] if st != 0xD else data

    def free_data(self, e):
        st, key = e[0] >> 4, r16(e, 0x11)
        def idx(b):
            x = self.blk(b); return [x[i] | x[256 + i] << 8 for i in range(256)]
        if st == 1: self.setfree(key)
        elif st == 2:
            for p in idx(key):
                if p: self.setfree(p)
            self.setfree(key)
        elif st == 3:
            for m in idx(key)[:128]:
                if m:
                    for p in idx(m):
                        if p: self.setfree(p)
                    self.setfree(m)
            self.setfree(key)

    def write_data(self, data):
        """grava os dados; -> (storage, key, blocos usados)"""
        nd = max(1, (len(data) + 511) // 512)
        need = nd + (0 if nd == 1 else (1 if nd <= 256 else 1 + (nd + 255) // 256))
        if need > self.nfree(): raise ProErr(0x48)
        def put(i):
            b = self.alloc()
            chunk = bytes(data[i * 512:(i + 1) * 512]); chunk += bytes(512 - len(chunk))
            self.setblk(b, bytearray(chunk)); return b
        if nd == 1: return 1, put(0), 1
        if nd <= 256:
            key = self.alloc(); ix = bytearray(512)
            for i in range(nd):
                b = put(i); ix[i] = b & 255; ix[256 + i] = b >> 8
            self.setblk(key, ix); return 2, key, nd + 1
        key = self.alloc(); master = bytearray(512); used = 1
        for j in range((nd + 255) // 256):
            m = self.alloc(); ix = bytearray(512); used += 1
            for i in range(j * 256, min(nd, (j + 1) * 256)):
                b = put(i); ix[i - j * 256] = b & 255; ix[256 + i - j * 256] = b >> 8; used += 1
            self.setblk(m, ix); master[j] = m & 255; master[256 + j] = m >> 8
        self.setblk(key, master)
        return 3, key, used

    # ---- operacoes de arquivo ----
    def _count(self, dirkey, delta):
        b = self.blk(dirkey); w16(b, 0x25, r16(b, 0x25) + delta); self.setblk(dirkey, b)

    def free_entry(self, dirkey):
        for b, o in self.entries(dirkey):
            if self.ent(b, o)[0] >> 4 == 0: return b, o
        if dirkey == 2: raise ProErr(0x49)
        # pasta: acrescenta um bloco
        last = self.dir_blocks(dirkey)[-1]
        nb = self.alloc()
        x = bytearray(512); w16(x, 0, last); self.setblk(nb, x)
        lb = self.blk(last); w16(lb, 2, nb); self.setblk(last, lb)
        return nb, 4

    def create(self, path, ftype, aux, access=0xC3, storage=1, cd=0, ct=0):
        if self.wp: raise ProErr(0x2B)
        dk, b, o = self.lookup(path)
        if b is not None: raise ProErr(0x47)
        name = self.split(path)[-1]
        fb, fo = self.free_entry(dk)
        key = self.alloc(); self.setblk(key, bytearray(512))
        e = bytearray(E)
        if storage == 0xD:
            hdr = bytearray(512)
            hdr[4] = 0xE0 | len(name); hdr[5:5 + len(name)] = name.encode(); hdr[0x14] = 0x75
            hdr[0x22] = 0xC3; hdr[0x23] = E; hdr[0x24] = 13
            w16(hdr, 0x27, fb); hdr[0x29] = (fo - 4) // E + (1 if fb != dk else 0); hdr[0x2A] = E
            self.setblk(key, hdr)
            ftype, eof = 0x0F, 512
        else: eof = 0
        e[0] = (storage << 4) | len(name); e[1:1 + len(name)] = name.encode()
        e[0x10] = ftype; w16(e, 0x11, key); w16(e, 0x13, 1)
        e[0x15] = eof & 255; e[0x16] = eof >> 8
        w16(e, 0x18, cd); w16(e, 0x1A, ct); e[0x1E] = access; w16(e, 0x1F, aux)
        w16(e, 0x21, cd); w16(e, 0x23, ct); w16(e, 0x25, dk)
        self.setent(fb, fo, e); self._count(dk, +1)

    def write(self, path, data):
        if self.wp: raise ProErr(0x2B)
        dk, b, o = self.lookup(path)
        e = self.ent(b, o)
        self.free_data(e)
        try:
            st, key, used = self.write_data(data)
        except ProErr:
            st, key, used = self.write_data(b'')   # disco cheio: fica vazio
            e[0] = (st << 4) | (e[0] & 15); w16(e, 0x11, key); w16(e, 0x13, used)
            e[0x15] = e[0x16] = e[0x17] = 0
            self.setent(b, o, e); raise
        e[0] = (st << 4) | (e[0] & 15); w16(e, 0x11, key); w16(e, 0x13, used)
        n = len(data); e[0x15] = n & 255; e[0x16] = (n >> 8) & 255; e[0x17] = n >> 16
        self.setent(b, o, e)

    def destroy(self, path):
        if self.wp: raise ProErr(0x2B)
        dk, b, o = self.lookup(path)
        if b is None: raise ProErr(0x46)
        e = self.ent(b, o)
        if not e[0x1E] & 0x80: raise ProErr(0x4E)
        self.free_data(e)
        e[0] = 0; self.setent(b, o, e); self._count(dk, -1)

    def entry(self, path):
        dk, b, o = self.lookup(path)
        if b is None: raise ProErr(0x46)
        return b, o, self.ent(b, o)


def formata(nome, total):
    """volume ProDOS vazio (como o FILER), sem bootblock"""
    d = bytearray(total * 512)
    nbm = (total + 4095) // 4096
    for b in range(2, 6):
        x = bytearray(512)
        w16(x, 0, 0 if b == 2 else b - 1); w16(x, 2, 0 if b == 5 else b + 1)
        if b == 2:
            x[4] = 0xF0 | len(nome); x[5:5 + len(nome)] = nome.encode()
            x[0x22] = 0xC3; x[0x23] = E; x[0x24] = 13; w16(x, 0x27, 6); w16(x, 0x29, total)
        d[b * 512:(b + 1) * 512] = x
    for b in range(6 + nbm, total):
        d[6 * 512 + b // 8] |= 0x80 >> (b % 8)
    return d


PO2DO = [0, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 15]

def po2do(d):
    o = bytearray(len(d))
    for b in range(len(d) // 512):
        t, h = b // 8, (b % 8) * 2
        for k in range(2):
            s = PO2DO[h + k]
            o[t * 4096 + s * 256:t * 4096 + s * 256 + 256] = d[b * 512 + k * 256:b * 512 + k * 256 + 256]
    return o

def do2po(d):
    o = bytearray(len(d))
    for b in range(len(d) // 512):
        t, h = b // 8, (b % 8) * 2
        for k in range(2):
            s = PO2DO[h + k]
            o[b * 512 + k * 256:b * 512 + k * 256 + 256] = d[t * 4096 + s * 256:t * 4096 + s * 256 + 256]
    return o

def mk2mg(d):
    import struct
    h = bytearray(64)
    h[0:4] = b'2IMG'; h[4:8] = b'TEST'
    struct.pack_into('<HHI', h, 8, 64, 1, 1)
    struct.pack_into('<III', h, 16, 0, len(d) // 512, 64)
    struct.pack_into('<I', h, 28, len(d))
    return bytes(h) + bytes(d)
