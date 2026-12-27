#!/usr/bin/env python3
"""bp7: store, wait, forward. A bench-sized Bundle Protocol 7 node (RFC 9171 format, CRC-32C, ipn addresses).

For learning on your own bench. The bundle format is the real one; the transport is not TCPCLv4 (RFC 9174), only a length,
the bundle and a one-byte answer. No BPSec: anyone who reaches the port can hand in a bundle, so keep it behind the firewall.

  bp7.py DIR NODE send DSTNODE.SERVICE FILE [--life 1209600] [--urgent]
  bp7.py DIR NODE listen ADDR PORT [--relay NODE]      --relay: also accept mail for that node and pass it on
  bp7.py DIR NODE run HOST PORT [--every 30] [--timeout 15]
"""
import os, sys, time, socket, hashlib, threading, argparse
from pathlib import Path
EPOCH, MAX = 946684800, 64 << 20      # DTN time starts at 2000-01-01; 64 MB is the largest bundle we accept
class Bad(ValueError): pass
_T = []
for _i in range(256):
    for _ in range(8): _i = _i >> 1 ^ (0x82F63B78 if _i & 1 else 0)
    _T.append(_i)
def crc32c(b):
    c = 0xffffffff
    for x in b: c = _T[(c ^ x) & 255] ^ c >> 8
    return (c ^ 0xffffffff).to_bytes(4, 'big')
def cbor(v):
    def head(t, n):
        for size, add in ((0, None), (1, 24), (2, 25), (4, 26), (8, 27)):
            if (size == 0 and n < 24) or (size and n < 1 << 8*size): return bytes([t << 5 | (n if add is None else add)]) + (n.to_bytes(size, 'big') if size else b'')
    if isinstance(v, int): return head(0, v)
    if isinstance(v, bytes): return head(2, len(v)) + v
    return head(4, len(v)) + b''.join(map(cbor, v))
def item(b, i, depth=0):
    """One CBOR item: unsigned number, byte string or list, in its shortest form only."""
    if i >= len(b) or depth > 4: raise Bad('truncated or nested too deep')
    t, n = b[i] >> 5, b[i] & 31; i += 1
    if n > 27 or t not in (0, 2, 4): raise Bad('not used in a bundle')
    if n > 23:
        size = 1 << n - 24; low = 24 if size == 1 else 1 << 4*size
        if i + size > len(b): raise Bad('truncated')
        n = int.from_bytes(b[i:i+size], 'big'); i += size
        if n < low: raise Bad('not the shortest form')
    if t == 0: return n, i
    if n > len(b) - i: raise Bad('truncated')
    if t == 2: return b[i:i+n], i + n
    out = []
    for _ in range(n): v, i = item(b, i, depth + 1); out.append(v)
    return out, i
def seal(fields, crc):
    return cbor(fields[:-1] + [crc32c(cbor(fields[:-1] + [bytes(4)]))]) if crc else cbor(fields[:-1])
def primary(dst, src, report, created, life, flags=0, crc=True):
    e = lambda x: [2, list(x)]
    return seal([7, flags, 2 if crc else 0, e(dst), e(src), e(report), list(created), life, 0], crc)
def payload(data, crc=True): return seal([1, 1, 0, 2 if crc else 0, data, 0], crc)
def bundle(dst, src, data, life, created=None):
    created = created or (int((time.time() - EPOCH) * 1000), int.from_bytes(os.urandom(4), 'big'))
    return b'\x9f' + primary(dst, src, src, created, int(life * 1000)) + payload(data) + b'\xff'
def parse(b):
    if b[:1] != b'\x9f': raise Bad('not a bundle')
    p, i = item(b, 1); d, j = item(b, i)
    if b[j:] != b'\xff': raise Bad('truncated, or more blocks than this tool knows')
    try:
        if len(p) != 9 or len(d) != 6 or p[0] != 7 or p[2] != 2 or d[3] != 2 or d[:3] != [1, 1, 0]: raise Bad('unexpected block')
        for blk in (p, d):
            if blk[-1] != crc32c(cbor(blk[:-1] + [bytes(4)])): raise Bad('checksum')
        (s1, dst), (s2, src), (when, seq) = p[3], p[4], p[6]
        if (s1, s2) != (2, 2) or not all(isinstance(x, int) for x in (*dst, *src, when, seq, p[7])) or len(dst) != 2 or len(src) != 2: raise Bad('address')
    except (TypeError, IndexError, ValueError) as e: raise Bad(str(e)) from e
    return dict(dst=tuple(dst), src=tuple(src), created=(when, seq), dies=EPOCH + (when + p[7]) / 1000, data=d[4])
def read(s, n):
    out = bytearray()
    while len(out) < n:
        x = s.recv(min(65536, n - len(out)))
        if not x: raise ConnectionError('link lost')
        out += x
    return bytes(out)
class Node:
    """out/ holds what we still owe, in/ what we received, seen/ the name of every bundle ever accepted."""
    def __init__(self, root, number, relay=()):
        self.root, self.n, self.relay, self.lock = Path(root), number, set(relay), threading.Lock()
        for x in ('out', 'in', 'seen'): (self.root / x).mkdir(parents=True, exist_ok=True, mode=0o700)
    def _save(self, d, name, data):
        t = self.root / d / ('.' + name)
        with open(t, 'wb') as f: f.write(data); f.flush(); os.fsync(f.fileno())
        t.replace(self.root / d / name)
        fd = os.open(self.root / d, os.O_RDONLY); os.fsync(fd); os.close(fd)      # the new name has to survive a power cut too
    def _list(self, d): return sorted(p for p in (self.root / d).iterdir() if not p.name.startswith('.'))
    def put(self, dst, data, life, urgent=False): self._save('out', f'{0 if urgent else 1}-{time.time_ns():020d}-{os.urandom(3).hex()}', bundle(dst, (self.n, 1), data, life))
    def waiting(self): return len(self._list('out'))
    def inbox(self): return [parse(p.read_bytes()) for p in self._list('in')]
    def flush(self, host, port, timeout=15):
        """Send what we owe, urgent first. A bundle is deleted only after the other side says it is on disk."""
        sent = 0
        for p in self._list('out'):
            b = p.read_bytes()
            if parse(b)['dies'] < time.time(): p.unlink(); continue
            try:
                with socket.create_connection((host, port), timeout) as s:
                    s.sendall(len(b).to_bytes(4, 'big') + b)
                    if read(s, 1) != b'\x01': continue          # refused: keep it, try the next one
            except OSError: break                               # no link: keep everything
            p.unlink(); sent += 1
        return sent
    def accept(self, b):
        x = parse(b)
        mine = x['dst'][0] == self.n
        if not mine and x['dst'][0] not in self.relay: raise Bad('not for this node, and not one we carry mail for')
        if x['dies'] < time.time(): raise Bad('expired')
        name = hashlib.sha256(repr((x['src'], x['created'])).encode()).hexdigest()
        with self.lock:
            if not (self.root / 'seen' / name).exists():
                self._save('in' if mine else 'out', f'{"" if mine else "1-"}{time.time_ns():020d}-{name[:16]}', b); self._save('seen', name, b'')
    def _one(self, c):
        with c:
            c.settimeout(60)
            try:
                n = int.from_bytes(read(c, 4), 'big')
                if n > MAX: return
                try: self.accept(read(c, n)); c.sendall(b'\x01')
                except Bad: c.sendall(b'\x00')
            except OSError: pass
    def serve(self, addr, port):
        l = socket.create_server((addr, port))
        def loop():
            while True:
                try: c, _ = l.accept()
                except OSError: return
                threading.Thread(target=self._one, args=(c,), daemon=True).start()
        threading.Thread(target=loop, daemon=True).start(); return l
def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); a.add_argument('dir'); a.add_argument('node', type=int); s = a.add_subparsers(dest='cmd', required=True)
    x = s.add_parser('send'); x.add_argument('to'); x.add_argument('file'); x.add_argument('--life', type=float, default=14*86400); x.add_argument('--urgent', action='store_true')
    x = s.add_parser('listen'); x.add_argument('addr'); x.add_argument('port', type=int); x.add_argument('--relay', type=int, action='append', default=[], metavar='NODE')
    x = s.add_parser('run'); x.add_argument('host'); x.add_argument('port', type=int); x.add_argument('--every', type=float, default=30); x.add_argument('--timeout', type=float, default=15)
    o = a.parse_args(); n = Node(o.dir, o.node, getattr(o, 'relay', ()))
    if o.cmd == 'send': n.put(tuple(map(int, o.to.split('.'))), Path(o.file).read_bytes(), o.life, o.urgent); print(n.waiting(), 'waiting')
    elif o.cmd == 'listen': n.serve(o.addr, o.port); threading.Event().wait()
    else:
        while True:
            k = n.flush(o.host, o.port, o.timeout)
            if k: print(time.strftime('%FT%TZ', time.gmtime()), k, 'delivered,', n.waiting(), 'waiting', flush=True)
            time.sleep(o.every)
if __name__ == '__main__': main()
