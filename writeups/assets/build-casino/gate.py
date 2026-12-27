#!/usr/bin/env python3
"""gate: a router change goes in only when two people from two departments have signed exactly this file.

  gate.py new CHANGE.rsc --device floor --author maria --why "..." [--hours 1]     writes CHANGE.ticket
  ssh-keygen -Y sign -n casino-change -f ~/.ssh/id_ed25519 CHANGE.ticket           each signer, on their own computer
      then rename CHANGE.ticket.sig to CHANGE.ticket.NAME.sig
  gate.py apply CHANGE.rsc          gate.py audit          (both read /etc/gate/gate.json)

Safe default: anything it doesn't recognise as harmless needs a third signature, from AUDIT. For routers you are responsible for.
"""
import re, sys, json, time, hashlib, argparse, subprocess, fcntl, os, secrets
from pathlib import Path
NS, LONGEST = 'casino-change', 4 * 3600
FIELDS = {'id': str, 'device': str, 'author': str, 'why': str, 'from': int, 'to': int, 'sha256': str}
class No(Exception): pass
sha = lambda text: hashlib.sha256(text.encode()).hexdigest()
def ticket(tid, device, author, why, start, end, text): return json.dumps({'id': tid, 'device': device, 'author': author, 'why': why, 'from': start, 'to': end, 'sha256': sha(text)}, indent=1) + '\n'
# What two signatures may do. Everything else, and everything we can't read with certainty, needs AUDIT as well.
MENU = r'/(ip firewall (filter|nat|address-list)|ip address|ip route|ip dns static|interface vlan)'
WORD = r'"[^"\\\[\]{}$;]*"|[\w.,:/!*+-]+'
FIND = rf'\[find( +[\w-]+[=~]({WORD}))*\]'
ARGS = rf'( +({FIND}|[\w-]+=({WORD}|{FIND})|[\w*.-]+))*'
PLAIN = re.compile(rf'({MENU}|({MENU} +)?(add|set|remove|enable|disable|move){ARGS}) *')
def harmless(text):
    if re.search(r'[^\x20-\x7e\n]', text): return False
    lines = [l.strip() for l in re.sub(r'\\\n *', '', text).split('\n')]; lines = [l for l in lines if l and not l.startswith('#')]
    return bool(lines) and lines[0].startswith('/') and all(PLAIN.fullmatch(l) for l in lines)
class Gate:
    def __init__(self, signers, people, ledger, owners, run): self.signers, self.people, self.ledger, self.owners, self.run = Path(signers), json.loads(Path(people).read_text()), Path(ledger), owners, run
    def past(self): return [json.loads(l) for l in self.ledger.read_text().splitlines()] if self.ledger.exists() else []
    def note(self, **k):
        with open(self.ledger, 'a') as f: f.write(json.dumps(k) + '\n'); f.flush(); os.fsync(f.fileno())
    def signed(self, path, raw):
        who = set()
        for s in sorted(path.parent.glob(path.name + '.*.sig')):
            p = s.name[len(path.name) + 1:-4]
            if p not in self.people: raise No(f'unknown person: {p}')
            r = subprocess.run(['ssh-keygen', '-Y', 'verify', '-f', self.signers, '-I', p, '-n', NS, '-s', s], input=raw, capture_output=True)
            if r.returncode: raise No(f'bad signature: {p}')
            who.add(p)
        return who
    def check(self, change, now):
        text = change.read_bytes().decode(); path = change.with_suffix('.ticket'); raw = path.read_bytes()       # read once, then judge only what was read
        who = self.signed(path, raw); dept = {self.people[p] for p in who}
        if len(who) < 2: raise No('two people have to sign')
        if len(dept) < 2: raise No('the signatures must come from two departments')
        try: t = json.loads(raw)
        except ValueError: raise No('the ticket is not readable')
        if not isinstance(t, dict) or set(t) != set(FIELDS) or any(type(t[k]) is not v for k, v in FIELDS.items()): raise No('the ticket does not have exactly the known fields')
        if t['sha256'] != sha(text): raise No('this is not the file they signed')
        if t['device'] not in self.owners: raise No('unknown device')
        if self.owners[t['device']] not in dept: raise No("the owner of this device hasn't signed")
        if not t['from'] <= now <= t['to'] or t['to'] - t['from'] > LONGEST: raise No('outside the agreed window, or a window longer than four hours')
        if any(x['id'] == t['id'] for x in self.past()): raise No('this ticket was used before')
        if 'AUDIT' not in dept and not harmless(text): raise No('this touches more than addresses and rules: AUDIT has to sign too')
        return t, text, sorted(who)
    def apply(self, change, now=None):
        with open(str(self.ledger) + '.lock', 'w') as l:
            fcntl.flock(l, fcntl.LOCK_EX); t, text, who = self.check(Path(change), now or time.time())
            self.note(id=t['id'], device=t['device'], signed=who, sha256=t['sha256'], at=int(now or time.time()))      # burned first: a half-done change is looked at, not retried
            p = self.run(t['device'], text); self.note(id=t['id'], device=t['device'], print=p); return p
def ssh_runner(conf):
    def ssh(d, cmd): c = conf['devices'][d]; r = subprocess.run(['ssh', *c.get('ssh', []), '-i', c['key'], '-o', 'BatchMode=yes', '-p', str(c.get('port', 22)), f"gate@{c['host']}", cmd], capture_output=True, text=True, errors='replace', timeout=120); return r.stdout.replace('\r', '') + r.stderr
    def show(d):
        m = re.search(r'PRINT=([0-9a-f]{32})\b', ssh(d, ':global now; /system script run print; :put ("PRINT=" . $now)'))
        if not m: raise RuntimeError(f'{d}: no fingerprint')
        return m[1]
    def run(d, text):
        c = conf['devices'][d]; f = Path(f'/tmp/gate-{secrets.token_hex(8)}.rsc'); f.touch(0o600); f.write_text(text)
        try: subprocess.run(['scp', '-q', '-O', *c.get('ssh', []), '-i', c['key'], '-o', 'BatchMode=yes', '-P', str(c.get('port', 22)), f, f"gate@{c['host']}:change.rsc"], check=True, timeout=60)
        finally: f.unlink()
        o = ssh(d, '/import file-name=change.rsc'); ssh(d, '/file remove [find name=change.rsc]')
        if 'successfully' not in o: raise RuntimeError(f'{d}: the import stopped half way, look at it now: {o.strip()[-200:]}')
        ssh(d, '/system script run approve'); return show(d)
    run.show = show; return run
def reach(run, d):
    try: return run.show(d)
    except (RuntimeError, subprocess.SubprocessError) as e: return f'no answer ({e})'
def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); a.add_argument('--conf', default='/etc/gate/gate.json'); s = a.add_subparsers(dest='cmd', required=True)
    x = s.add_parser('new'); x.add_argument('change', type=Path); [x.add_argument('--' + k, required=True) for k in ('device', 'author', 'why')]; x.add_argument('--hours', type=float, default=1)
    x = s.add_parser('apply'); x.add_argument('change', type=Path); s.add_parser('audit'); o = a.parse_args()
    if o.cmd == 'new': n = int(time.time()); t = o.change.with_suffix('.ticket'); t.write_text(ticket(f'{time.strftime("%Y%m%d")}-{secrets.token_hex(3)}', o.device, o.author, o.why, n, n + int(o.hours * 3600), o.change.read_bytes().decode())); print(t); return
    c = json.loads(Path(o.conf).read_text()); run = ssh_runner(c); g = Gate(c['signers'], c['people'], c['ledger'], {d: v['owner'] for d, v in c['devices'].items()}, run)
    if o.cmd == 'apply':
        try: print('applied, fingerprint', g.apply(o.change))
        except No as e: sys.exit(f'REFUSED: {e}')
        except (RuntimeError, OSError, subprocess.SubprocessError) as e: sys.exit(f'FAILED, go and look at {o.change}: {e}')
    else:
        bad = 0
        for d in c['devices']:
            want = next((x['print'] for x in reversed(g.past()) if x['device'] == d and 'print' in x), None); got = reach(run, d); same = want == got; bad += not same
            print(d, 'as approved' if same else f'NOT WHAT WAS APPROVED: {got}, the ledger says {want}')
        sys.exit(bad > 0)
if __name__ == '__main__': main()
