"""Do the Modbus rules fire on real packets?   SNORT=/path/to/snort python3 test_sensor.py   (writes a pcap, reads the alerts back)"""
import os, re, struct, subprocess, sys, tempfile, collections
from pathlib import Path
HERE = Path(__file__).resolve().parent
def csum(b):
    b += b'\0' * (len(b) % 2); s = sum(struct.unpack(f'>{len(b)//2}H', b)); s = (s >> 16) + (s & 0xffff); return ~(s + (s >> 16)) & 0xffff
ipb = lambda a: bytes(map(int, a.split('.')))
def pkt(src, dst, sp, dp, seq, ack, flags, data=b''):
    t = struct.pack('>HHIIBBHHH', sp, dp, seq, ack, 80, flags, 8192, 0, 0) + data; c = csum(ipb(src) + ipb(dst) + struct.pack('>BBH', 0, 6, len(t)) + t); t = t[:16] + struct.pack('>H', c) + t[18:]
    h = struct.pack('>BBHHHBBH4s4s', 69, 0, 20 + len(t), seq & 0xffff, 0, 64, 6, 0, ipb(src), ipb(dst)); h = h[:10] + struct.pack('>H', csum(h)) + h[12:]; return b'\2\0\0\0\0\1\2\0\0\0\0\2\x08\0' + h + t
BODY = {1: '00000001', 2: '00000001', 3: '00000001', 4: '00000001', 5: '0001ff00', 6: '00010063', 15: '0000000801ff', 16: '0000000102002a', 22: '000100f20025', 23: '00000001000000010200ff', 43: '0e0100'}
def adu(fc, tid): p = bytes([fc]) + bytes.fromhex(BODY[fc]); return struct.pack('>HHHB', tid, 0, len(p) + 1, 1) + p
def session(src, dst, sp, fcs, dp=502):
    s, r = 1000, 5000; o = [pkt(src, dst, sp, dp, s, 0, 2), pkt(dst, src, dp, sp, r, s + 1, 18), pkt(src, dst, sp, dp, s + 1, r + 1, 16)]; s += 1; r += 1
    for i, fc in enumerate(fcs):
        d = adu(fc, i + 1); o.append(pkt(src, dst, sp, dp, s, r, 24, d)); s += len(d)
        a = struct.pack('>HHHB', i + 1, 0, 3, 1) + bytes([fc | 128, 1]); o.append(pkt(dst, src, dp, sp, r, s, 24, a)); r += len(a)        # "illegal function" is a valid answer to anything
    return o + [pkt(src, dst, sp, dp, s, r, 17), pkt(dst, src, dp, sp, r, s + 1, 17), pkt(src, dst, sp, dp, s + 1, r + 1, 16)]
W, READ = [5, 6, 15, 16, 22, 23], [1, 2, 3, 4, 43]; PLC = '10.1.2.10'
def run(sessions):
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / 't.pcap'; b = struct.pack('<IHHiIII', 0xa1b2c3d4, 2, 4, 0, 0, 65535, 1)
        for i, p in enumerate(x for s in sessions for x in s): b += struct.pack('<IIII', 1700000000 + i // 100, i % 100 * 10000, len(p), len(p)) + p
        f.write_bytes(b); r = subprocess.run([os.environ.get('SNORT', 'snort'), '-c', 'sensor.lua', '-r', str(f), '-A', 'csv', '-q', '--lua', "alert_csv = { fields = 'sid src_addr' }", '-k', 'none'], cwd=HERE, capture_output=True, text=True, timeout=60)
        if r.returncode: raise SystemExit(f'snort: {r.returncode}\n{r.stdout[-1500:]}{r.stderr[-1500:]}')
        return collections.Counter(int(m[1]) for m in re.finditer(r'^(\d+), ?[\d.]+', r.stdout, re.M))
stranger, server = [1000000 + f for f in W], [1000100 + f for f in W]
CASES = [('every write from SCADA-A leaves a record', [session('10.2.0.10', PLC, 40000, W)], server), ('and from SCADA-B', [session('10.2.0.11', PLC, 40001, W)], server), ('a write from anybody else is an alarm', [session('10.3.0.20', PLC, 40002, W)], stranger),
         ('a neighbour of the servers is a stranger too', [session('10.2.0.51', PLC, 40003, W)], stranger), ('reading is silent, whoever reads', [session('10.2.0.10', PLC, 40004, READ), session('10.3.0.20', PLC, 40005, READ)], []),
         ('another port is not Modbus', [session('10.3.0.20', PLC, 40006, W, 102)], []), ('nor is a write to something that is no PLC', [session('10.2.0.10', '10.6.1.2', 40007, W)], []), ('the last cell is watched', [session('10.3.0.20', '10.1.4.10', 40008, [6])], [1000006]),
         ('a write hidden between reads is found', [session('10.3.0.20', PLC, 40009, [3, 3, 16, 3])], [1000016])]
bad = 0
for n, s, want in CASES:
    got = run(s); ok = got == collections.Counter(want); bad += not ok; print('ok  ' if ok else 'FAIL', n, '' if ok else f'got {dict(got)}, wanted {want}')
print(f'{len(CASES) - bad} of {len(CASES)}'); sys.exit(bad > 0)
