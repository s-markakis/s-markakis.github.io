#!/usr/bin/env python3
"""pace: the same packet, the same size, at the same beat, whether anybody is talking or not.

Two copies face each other across the outer tunnel. What arrives on the inside is cut up and carried in fixed-size UDP packets;
when there is nothing to carry the packets go out anyway, empty. The observer outside learns the beat and nothing else.
The idea is RFC 9347 (IP-TFS); the format is our own and only for the bench. No encryption here: the layers around it do that.

  pace.py MYPORT_IN PEER_IN  MYPORT_OUT PEER_OUT  MYIP PEERIP GWIP  [--size 1200] [--rate 100] [--off]
"""
import sys, time, socket, select, struct, argparse, collections
MORE = 0x8000       # this piece continues a frame that began in an earlier packet
def fill(q, size):
    """Take up to `size` bytes of queued frames. Each frame is preceded by its length; a zero length means the rest is padding."""
    out = bytearray()
    while q and len(out) + 2 < size:
        f, off = q[0]; room = size - len(out) - 2; part = f[off:off+room]
        out += struct.pack('!H', len(f) - off | (MORE if off else 0)) + part     # what is still to come of this frame, here and later
        if off + len(part) == len(f): q.popleft()
        else: q[0] = (f, off + len(part)); break
    return bytes(out).ljust(size, b'\0')
class Join:
    """The other half: put frames back together. A lost packet costs the frame it cut and no other."""
    def __init__(s): s.next, s.part, s.want = None, b'', 0
    def take(s, seq, b):
        out = []; i = 0
        if s.next is not None and seq != s.next: s.part, s.want = b'', 0       # a hole: whatever was half built is lost
        s.next = seq + 1 & 0xffffffff
        while i + 2 <= len(b):
            n = struct.unpack_from('!H', b, i)[0]; i += 2
            if not n: break
            more, n = n & MORE, n & ~MORE; d = b[i:i+n]; i += n
            if more and n != s.want: s.part, s.want = b'', 0; continue         # the rest of something we never saw begin
            s.part = s.part + d if more else d; s.want = n - len(d)
            if not s.want: out.append(s.part); s.part = b''
        return out
def ck(b): t = sum(struct.unpack(f'!{len(b)//2}H', b)); t = (t >> 16) + (t & 0xffff); return ~(t + (t >> 16)) & 0xffff
MAC = b'\x02\x50\xac\xe0'
def main():
    a = argparse.ArgumentParser(); [a.add_argument(x, type=int) for x in ('inp', 'inpeer', 'outp', 'outpeer')]; [a.add_argument(x) for x in ('ip', 'peer', 'gw')]
    a.add_argument('--size', type=int, default=1200); a.add_argument('--rate', type=float, default=100); a.add_argument('--off', action='store_true'); o = a.parse_args()
    def wire(p): s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 4 << 20); s.bind(('127.0.0.1', p)); s.setblocking(False); return s
    I, O = wire(o.inp), wire(o.outp); ip = lambda x: socket.inet_aton(x); mac = MAC + ip(o.ip)[2:]; gwmac = None; q = collections.deque(); j = Join(); seq = 0; beat = 1 / o.rate; due = time.monotonic(); lastarp = 0
    def send(s, p, b):
        try: s.sendto(b, ('127.0.0.1', p))
        except OSError: pass
    def out(body):
        nonlocal seq
        if gwmac is None: return
        u = struct.pack('!HHHHI', 4501, 4501, 12 + len(body), 0, seq) + body; seq = seq + 1 & 0xffffffff
        h = struct.pack('!BBHHHBBH4s4s', 0x45, 0, 20 + len(u), seq & 0xffff, 0, 64, 17, 0, ip(o.ip), ip(o.peer)); h = h[:10] + struct.pack('!H', ck(h)) + h[12:]
        send(O, o.outpeer, gwmac + mac + b'\x08\x00' + h + u)
    while True:
        now = time.monotonic()
        if gwmac is None and now - lastarp > 1: lastarp = now; send(O, o.outpeer, (b'\xff'*6 + mac + b'\x08\x06' + struct.pack('!HHBBH', 1, 0x800, 6, 4, 1) + mac + ip(o.ip) + bytes(6) + ip(o.gw)).ljust(60, b'\0'))
        if o.off:
            while q: f, _ = q.popleft(); out(struct.pack('!H', len(f)) + f)
            wait = .2
        else:
            while due <= now: out(fill(q, o.size)); due += beat
            if now - due > 1: due = now          # after a stall, no burst to catch up
            wait = max(0, due - now)
        for s in select.select([I, O], [], [], wait)[0]:
            for _ in range(64):
                try: f = s.recv(65535)
                except OSError: break
                if s is I:
                    if len(q) < 2000: q.append((f, 0))
                elif f[12:14] == b'\x08\x06' and len(f) >= 42:
                    if f[28:32] == ip(o.gw): gwmac = f[22:28]
                    if f[20:22] == b'\0\1' and f[38:42] == ip(o.ip): send(O, o.outpeer, (f[22:28] + mac + b'\x08\x06' + struct.pack('!HHBBH', 1, 0x800, 6, 4, 2) + mac + ip(o.ip) + f[22:32]).ljust(60, b'\0'))
                elif f[12:14] == b'\x08\x00' and f[23] == 17 and f[26:30] == ip(o.peer) and f[30:34] == ip(o.ip) and f[34:38] == struct.pack('!HH', 4501, 4501):
                    n = struct.unpack_from('!H', f, 38)[0]
                    for x in j.take(struct.unpack_from('!I', f, 42)[0], f[46:34+n]): send(I, o.inpeer, x)
if __name__ == '__main__': main()
