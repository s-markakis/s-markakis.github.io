#!/usr/bin/env python3
"""chain: a log where a changed line shows. Every line carries the hash of the line before it.

  chain.py FILE listen ADDR PORT --from IP [--from IP]     syslog in, one line each
  chain.py FILE verify [--head N:HASH]                     HEAD comes from the other department, never from this machine
  chain.py FILE head                                       the number to hand over
  chain.py FILE silent SECONDS                             fails when nothing has arrived for that long

It shows tampering; it doesn't prevent it. Whoever owns this machine can rewrite the whole file, which is why the head lives elsewhere.
"""
import sys, json, time, socket, hashlib, argparse
from pathlib import Path
class Broken(Exception): pass
def link(prev, n, at, text): return hashlib.sha256(json.dumps([prev, n, at, text]).encode()).hexdigest()
def verify(path, head=None):
    prev, n = '0' * 64, 0
    with open(path, encoding='utf-8') as f: lines = f.readlines()
    for n, l in enumerate(lines, 1):
        try: d = json.loads(l); ok = set(d) == {'n', 'at', 'text', 'hash'} and d['n'] == n and l.endswith('\n') and d['hash'] == link(prev, n, d['at'], d['text'])
        except (ValueError, TypeError): ok = False
        if not ok: raise Broken(f'line {n} does not follow from the one before it')
        prev = d['hash']
        if head and head[0] == n and head[1] != prev: raise Broken(f'line {n} is not the line the other department saw')
    if head and head[0] > n: raise Broken(f'the file ends at line {n}, the other department saw line {head[0]}')
    return n, prev
class Chain:
    def __init__(self, path): self.path = Path(path); self.path.touch(0o600); self.head = verify(self.path)
    def add(self, text, at=None):
        n, at = self.head[0] + 1, at or int(time.time()); h = link(self.head[1], n, at, text)
        with open(self.path, 'a', encoding='utf-8') as f: f.write(json.dumps({'n': n, 'at': at, 'text': text, 'hash': h}) + '\n')
        self.head = (n, h)
def listen(c, sock, allowed):
    while True:
        b, (ip, _) = sock.recvfrom(8192)
        if ip in allowed: c.add(f'{ip} ' + b.decode('utf-8', 'backslashreplace'))
def silent(path, limit, now=None):
    with open(path, encoding='utf-8') as f: last = max((json.loads(l)['at'] for l in f), default=0)
    gap = int((now or time.time()) - last); return gap if gap > limit else None
def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); a.add_argument('file'); s = a.add_subparsers(dest='cmd', required=True)
    x = s.add_parser('listen'); x.add_argument('addr'); x.add_argument('port', type=int); x.add_argument('--from', dest='src', action='append', required=True)
    x = s.add_parser('verify'); x.add_argument('--head'); s.add_parser('head'); x = s.add_parser('silent'); x.add_argument('limit', type=int); o = a.parse_args()
    try:
        if o.cmd == 'listen': k = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); k.bind((o.addr, o.port)); listen(Chain(o.file), k, o.src)
        elif o.cmd == 'verify': h = o.head and o.head.split(':'); print('whole:', '%d lines, %s' % verify(o.file, h and (int(h[0]), h[1])))
        elif o.cmd == 'head': print('%d:%s' % verify(o.file))
        else:
            g = silent(o.file, o.limit)
            if g: sys.exit(f'SILENT for {g} s')
    except Broken as e: sys.exit(f'TAMPERED: {e}')
if __name__ == '__main__': main()
