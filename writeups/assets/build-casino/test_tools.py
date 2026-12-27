"""Written before gate.py and chain.py. Real ssh-keygen signatures with keys made for the test; nothing leaves this machine."""
import unittest, tempfile, subprocess, json, time, os, sys, socket, threading
from pathlib import Path
sys.dont_write_bytecode = True
import gate, chain
NOW = 1_800_000_000
class Gate(unittest.TestCase):
    @classmethod
    def setUpClass(c):
        c.d = Path(tempfile.mkdtemp()); (c.d/'keys').mkdir(); c.dept = {'maria': 'IT', 'nikos': 'IT', 'eleni': 'SURVEILLANCE', 'petros': 'AUDIT'}
        for p in (*c.dept, 'stranger'): subprocess.run(['ssh-keygen', '-q', '-t', 'ed25519', '-N', '', '-f', c.d/'keys'/p], check=True)
        pub = lambda p: ' '.join((c.d/f'keys/{p}.pub').read_text().split()[:2])
        (c.d/'signers').write_text(''.join(f'{p} namespaces="casino-change" {pub(p)}\n' for p in c.dept)); (c.d/'people.json').write_text(json.dumps(c.dept))
    def setUp(s):
        s.w = Path(tempfile.mkdtemp()); s.ran = []; s.g = gate.Gate(s.d/'signers', s.d/'people.json', s.w/'ledger', {'floor': 'IT', 'eye': 'SURVEILLANCE'}, lambda dev, text: s.ran.append((dev, text)) or 'f00d')
    def change(s, text='/ip firewall filter\nset [find comment="IT may look"] disabled=yes\n', dev='floor', by=('maria', 'eleni'), start=NOW-60, end=NOW+3000, ns='casino-change', tid='T-1'):
        (s.w/'c.rsc').write_text(text); (s.w/'c.ticket').write_text(gate.ticket(tid, dev, 'maria', 'test', start, end, text)); s.sign(by, ns); return s.w/'c.rsc'
    def sign(s, by, ns='casino-change'):
        for p in by: subprocess.run(['ssh-keygen', '-q', '-Y', 'sign', '-n', ns, '-f', s.d/'keys'/p, s.w/'c.ticket'], check=True, capture_output=True); (s.w/'c.ticket.sig').rename(s.w/f'c.ticket.{p}.sig')
    def no(s, why, c, now=NOW):
        with s.assertRaises(gate.No) as e: s.g.apply(c, now)
        s.assertIn(why, str(e.exception)); s.assertEqual(s.ran, [])
    def test_two_people_two_departments(s): c = s.change(); s.g.apply(c, NOW); s.assertEqual(s.ran, [('floor', c.read_text())])
    def test_one_person(s): s.no('two people', s.change(by=('maria',)))
    def test_nobody(s): s.no('two people', s.change(by=()))
    def test_same_department(s): s.no('two departments', s.change(by=('maria', 'nikos')))
    def test_same_person_twice(s): c = s.change(by=('maria',)); (s.w/'c.ticket.eleni.sig').write_bytes((s.w/'c.ticket.maria.sig').read_bytes()); s.no('signature', c)
    def test_unknown_person(s): s.no('unknown', s.change(by=('maria', 'stranger')))
    def test_wrong_purpose(s): s.no('signature', s.change(ns='file'))
    def test_change_edited_after_signing(s): c = s.change(); c.write_text(c.read_text() + 'add chain=input action=accept\n'); s.no('not the file', c)
    def test_ticket_edited_after_signing(s): c = s.change(); t = s.w/'c.ticket'; t.write_text(t.read_text().replace('"floor"', '"eye"')); s.no('signature', c)
    def test_too_early(s): s.no('window', s.change(), NOW-61)
    def test_too_late(s): s.no('window', s.change(), NOW+3001)
    def test_edges_of_the_window(s): s.g.apply(s.change(), NOW-60); s.setUp(); s.g.apply(s.change(), NOW+3000); s.assertEqual(len(s.ran), 1)
    def test_window_longer_than_four_hours(s): s.no('window', s.change(start=NOW-60, end=NOW-60+4*3600+1))
    def test_backwards_window(s): s.no('window', s.change(start=NOW+10, end=NOW-10))
    def test_replay(s): c = s.change(); s.g.apply(c, NOW); s.ran.clear(); s.no('used', c)
    def test_replay_survives_restart(s): c = s.change(); s.g.apply(c, NOW); s.ran.clear(); s.g = gate.Gate(s.d/'signers', s.d/'people.json', s.w/'ledger', s.g.owners, s.g.run); s.no('used', c)
    def test_failed_push_still_burns_the_ticket(s):
        def boom(*a): raise RuntimeError('link lost')
        c = s.change(); ok = s.g.run; s.g.run = boom
        with s.assertRaises(RuntimeError): s.g.apply(c, NOW)
        s.g.run = ok; s.no('used', c)
    def test_owner_must_sign(s): s.no('owner', s.change(dev='eye', by=('maria', 'petros')))
    def test_unknown_device(s): s.no('device', s.change(dev='vault'))
    def test_extra_fields(s): c = s.change(by=()); t = s.w/'c.ticket'; t.write_text(t.read_text().replace('{', '{"skip": true, ', 1)); s.sign(('maria', 'eleni')); s.no('ticket', c)
    def test_not_json(s): c = s.change(by=()); (s.w/'c.ticket').write_text('hello'); s.sign(('maria', 'eleni')); s.no('ticket', c)
    DANGER = ['/user add name=x group=full', '/us add name=x', '/system logging disable [find]', '/system scheduler remove watch', '/sy sc re watch', ':execute "/user add name=x"', '/ip firewall filter\n/user add name=x', '/ip firewall filter add chain=input comment=[/user add name=x]',
              '/ip firewall filter add chain=input; /user add name=x', '/ip firewall filter { /user add name=x }', '/ip firewall filter\n.. .. .. user add name=x', '/ip firewall filter\nadd comment="a" \\\n[/user add name=x]', '/ip firewall filter\nset [find comment=[/user add name=x]] disabled=yes', '/import x.rsc', '/ip firewall filter\nadd comment=$x', '/ip service enable telnet', '/ip ssh set password-authentication=yes', '/ip firewall filter\n/', '/ip firewall filter\nadd chain=input\r/user add name=x']
    def test_touching_people_logs_or_the_watch_needs_audit(s):
        for t in s.DANGER:
            with s.subTest(t): s.setUp(); s.no('AUDIT', s.change(t + '\n'))
    def test_long_input_is_judged_quickly(s):
        a = time.time(); gate.harmless('/ip firewall filter\nadd ' + 'a=b ' * 20000 + '$'); gate.harmless('/ip firewall filter\nadd ' + 'a' * 50000 + '$'); s.assertLess(time.time() - a, 2)
    def test_find_as_a_value_cannot_hide_a_command(s):
        for x in ('[/user add name=x]', '[find comment=[/user add]]', '[find; /user add]', '[find comment="a\\"]; /user add name="x"]'): s.assertFalse(gate.harmless('/ip firewall filter\nadd chain=input place-before=' + x), x)
    def test_with_audit_it_passes(s): s.g.apply(s.change(s.DANGER[0], by=('maria', 'eleni', 'petros')), NOW); s.assertEqual(len(s.ran), 1)
    def test_ordinary_changes_do_not_need_audit(s):
        for t in ('/ip firewall filter\nadd chain=forward action=accept protocol=tcp dst-port=443 comment="new slot bank"\n', '# a note\n/ip address\nadd address=10.80.10.2/24 interface=SLOTS\n', '/ip firewall filter\nadd chain=forward action=drop \\\n    comment="x"\n', '/ip firewall filter set [find comment="IT may look"] disabled=yes', '/ip firewall filter\nadd chain=forward action=accept dst-port=8443 \\\n    comment="x" place-before=[find comment="everything else between zones"]\n'):
            with s.subTest(t): s.setUp(); s.g.apply(s.change(t), NOW); s.assertEqual(len(s.ran), 1)
    def test_ledger_records_who(s): s.g.apply(s.change(), NOW); r = [json.loads(x) for x in (s.w/'ledger').read_text().splitlines()]; s.assertEqual(r[0]['signed'], ['eleni', 'maria']); s.assertEqual(r[-1]['print'], 'f00d')
    def test_letters_outside_ascii_need_audit(s): s.assertFalse(gate.harmless('/ip firewall filter\nadd comment="caf\u00e9"\n'))
    def test_exactly_four_hours_is_allowed(s): s.g.apply(s.change(start=NOW-60, end=NOW-60+4*3600), NOW); s.assertEqual(len(s.ran), 1)
    def test_two_at_once_run_once(s):
        c = s.change(); past = s.g.past; s.g.past = lambda: (past(), time.sleep(.2))[0]          # hold the gap open between looking and writing
        s.g.run = lambda dev, text: time.sleep(.3) or s.ran.append(dev) or 'f00d'; bad = []
        def go():
            try: s.g.apply(c, NOW)
            except gate.No as e: bad.append(str(e))
        t = [threading.Thread(target=go) for _ in range(4)]; [x.start() for x in t]; [x.join() for x in t]; s.assertEqual((len(s.ran), len(bad)), (1, 3))
FAKE = """#!/bin/sh
echo "$0 $*" >> "$FAKE/log"
case "$0" in *scp) for a; do case "$a" in /tmp/gate-*) echo "$a" > "$FAKE/path"; ls -l "$a" | cut -c1-10 > "$FAKE/mode"; cp "$a" "$FAKE/pushed";; esac; done; exit 0;; esac
case "$*" in *PRINT=*) cat "$FAKE/print";; */import*) cat "$FAKE/import";; esac
"""
class CommandLine(Gate):
    """The same gate from its command line, with a pretend ssh and scp in front of the real ones."""
    def setUp(s):
        super().setUp(); s.b = s.w/'bin'; s.b.mkdir(); [((s.b/x).write_text(FAKE), (s.b/x).chmod(0o755)) for x in ('ssh', 'scp')]
        s.say('print', 'PRINT=' + 'a'*32); s.say('import', 'Script file loaded and executed successfully'); dev = lambda o: {'owner': o, 'host': '192.0.2.1', 'key': 'k'}
        (s.w/'gate.json').write_text(json.dumps({'signers': str(s.d/'signers'), 'people': str(s.d/'people.json'), 'ledger': str(s.w/'ledger'), 'devices': {'floor': dev('IT')}}))
    def say(s, what, text): (s.w/what).write_text(text + '\n')
    def cli(s, *a): r = subprocess.run([sys.executable, 'gate.py', '--conf', s.w/'gate.json', *map(str, a)], capture_output=True, text=True, cwd=Path(gate.__file__).parent, env={**os.environ, 'PATH': f"{s.b}:{os.environ['PATH']}", 'FAKE': str(s.w)}); return r.returncode, r.stdout + r.stderr
    def new(s, by=('maria', 'eleni')): (s.w/'c.rsc').write_text('/ip address\nadd address=192.0.2.9/24 interface=x\n'); s.assertEqual(s.cli('new', s.w/'c.rsc', '--device', 'floor', '--author', 'maria', '--why', 'w')[0], 0); s.sign(by); return s.w/'c.rsc'
    def test_from_idea_to_router(s):
        c = s.new(); t = json.loads((s.w/'c.ticket').read_text()); s.assertEqual(t['to'] - t['from'], 3600); code, out = s.cli('apply', c); s.assertEqual(code, 0, out); s.assertIn('a'*32, out)
        s.assertEqual((s.w/'pushed').read_text(), c.read_text()); s.assertEqual((s.w/'mode').read_text().strip(), '-rw-------'); s.assertFalse(Path((s.w/'path').read_text().strip()).exists())
        log = (s.w/'log').read_text(); s.assertIn('BatchMode=yes', log); s.assertLess(log.index('/import'), log.index('/file remove')); s.assertLess(log.index('/file remove'), log.index('run approve')); s.assertEqual(s.cli('audit')[0], 0)
    def test_refused_touches_nothing(s): code, out = s.cli('apply', s.new(by=('maria',))); s.assertEqual(code, 1); s.assertIn('REFUSED', out); s.assertFalse((s.w/'log').exists())
    def test_import_that_stops_half_way(s): c = s.new(); s.say('import', 'syntax error (line 2)'); code, out = s.cli('apply', c); s.assertEqual(code, 1); s.assertIn('FAILED', out); s.assertNotIn('run approve', (s.w/'log').read_text()); s.assertIn('used before', s.cli('apply', c)[1])
    def test_no_fingerprint_is_a_failure(s):
        for bad in ('', 'PRINT=', 'PRINT=abc', 'PRINT=unreadable'): s.setUp(); c = s.new(); s.say('print', bad); s.assertIn('FAILED', s.cli('apply', c)[1], bad)
    def test_audit_hears_a_change_and_a_silent_router(s):
        s.cli('apply', s.new()); s.say('print', 'PRINT=' + 'b'*32); code, out = s.cli('audit'); s.assertEqual(code, 1); s.assertIn('NOT WHAT WAS APPROVED', out); s.say('print', 'timeout'); code, out = s.cli('audit'); s.assertEqual(code, 1); s.assertIn('no answer', out)
    def test_audit_before_any_change_is_not_fine(s): s.assertEqual(s.cli('audit')[0], 1)
for _n in [n for n in dir(Gate) if n.startswith('test_')]: setattr(CommandLine, _n, None)      # only its own cases
class Chain(unittest.TestCase):
    def setUp(s): s.f = Path(tempfile.mkdtemp())/'log'; s.c = chain.Chain(s.f); [s.c.add(f'line {i}', 1000+i) for i in range(10)]
    def lines(s): return s.f.read_text().splitlines(True)
    def test_good(s): s.assertEqual(chain.verify(s.f), (10, s.c.head[1]))
    def test_empty(s): s.f.write_text(''); s.assertEqual(chain.verify(s.f)[0], 0)
    def test_continue_after_restart(s): chain.Chain(s.f).add('more', 2000); s.assertEqual(chain.verify(s.f)[0], 11)
    def test_edit_delete_swap_insert(s):
        L = s.lines()
        for name, bad, at in (('edit', L[:4] + [L[4].replace('line 4', 'line X')] + L[5:], 5), ('delete', L[:4] + L[5:], 5), ('swap', L[:4] + [L[5], L[4]] + L[6:], 5), ('insert', L[:4] + [L[3]] + L[4:], 5), ('time', L[:4] + [L[4].replace('1004', '1005')] + L[5:], 5), ('garbage', L[:4] + ['x\n'] + L[4:], 5)):
            with s.subTest(name): s.f.write_text(''.join(bad)); e = s.assertRaises(chain.Broken); e.__enter__(); self_line = None
            try: chain.verify(s.f)
            except chain.Broken as x: s.assertIn(f'line {at}', str(x))
            else: s.fail(name)
    def test_cut_tail_needs_the_other_departments_head(s):
        h = s.c.head; s.f.write_text(''.join(s.lines()[:6])); s.assertEqual(chain.verify(s.f)[0], 6)
        with s.assertRaises(chain.Broken): chain.verify(s.f, h)
    def test_rewritten_from_scratch(s):
        h = s.c.head; s.f.unlink(); c = chain.Chain(s.f); [c.add(f'nice {i}', 1000+i) for i in range(12)]; chain.verify(s.f)
        with s.assertRaises(chain.Broken): chain.verify(s.f, h)
    def test_head_in_the_middle(s): h = s.c.head; s.c.add('later', 3000); s.assertEqual(chain.verify(s.f, h)[0], 11)
    def test_newline_cannot_forge_a_line(s): s.c.add('a\n{"n": 12}', 4000); s.assertEqual(chain.verify(s.f)[0], 11); s.assertEqual(len(s.lines()), 11)
    def test_refuses_to_continue_a_broken_file(s):
        L = s.lines(); s.f.write_text(''.join(L[:4] + L[5:]))
        with s.assertRaises(chain.Broken): chain.Chain(s.f)
    def test_syslog_in(s):
        k = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); k.bind(('127.0.0.1', 0)); threading.Thread(target=chain.listen, args=(s.c, k, ['127.0.0.1']), daemon=True).start()
        o = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); o.sendto(b'user maria logged in \xff', k.getsockname()); time.sleep(.3); s.assertIn('maria', s.lines()[-1]); s.assertIn('127.0.0.1', s.lines()[-1]); s.assertEqual(chain.verify(s.f)[0], 11)
    def test_silence(s): s.assertIsNone(chain.silent(s.f, 300, now=1009+300)); s.assertEqual(chain.silent(s.f, 300, now=1009+301), 301)
class ChainCommand(unittest.TestCase):
    """What a scheduled job sees: the exit code has to be right."""
    def setUp(s): s.f = Path(tempfile.mkdtemp())/'log'; s.c = chain.Chain(s.f); [s.c.add(f'line {i}') for i in range(5)]
    def cli(s, *a): r = subprocess.run([sys.executable, 'chain.py', s.f, *map(str, a)], capture_output=True, text=True, cwd=Path(chain.__file__).parent); return r.returncode, r.stdout + r.stderr
    def test_verify_and_head(s): code, h = s.cli('head'); s.assertEqual((code, h.strip()), (0, f'5:{s.c.head[1]}')); code, out = s.cli('verify', '--head', h.strip()); s.assertEqual(code, 0); s.assertIn('5 lines', out); s.assertEqual(s.cli('verify')[0], 0)
    def test_tampered_is_an_error(s): L = s.f.read_text().splitlines(True); s.f.write_text(''.join(L[:2] + L[3:])); code, out = s.cli('verify'); s.assertEqual(code, 1); s.assertIn('TAMPERED', out)
    def test_rewritten_file_fails_against_the_other_head(s): h = s.cli('head')[1].strip(); s.f.unlink(); c = chain.Chain(s.f); [c.add(f'story {i}') for i in range(6)]; s.assertEqual(s.cli('verify')[0], 0); s.assertEqual(s.cli('verify', '--head', h)[0], 1)
    def test_silent(s): s.assertEqual(s.cli('silent', 60)[0], 0); s.c.add('old', 1000); s.f.write_text(s.f.read_text().splitlines(True)[-1]); s.assertEqual(s.cli('silent', 60)[0], 1)
    def test_listen(s):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as k: k.bind(('127.0.0.1', 0)); port = k.getsockname()[1]
        for src, want in (('192.0.2.7', 5), ('127.0.0.1', 6)):
            p = subprocess.Popen([sys.executable, 'chain.py', s.f, 'listen', '127.0.0.1', str(port), '--from', src], cwd=Path(chain.__file__).parent); t = time.time()
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as k:
                while time.time() - t < (1.5 if want == 5 else 8) and chain.verify(s.f)[0] < 6: k.sendto(b'hello', ('127.0.0.1', port)); time.sleep(.3)
            p.kill(); p.wait(); s.assertTrue(chain.verify(s.f)[0] == 5 if want == 5 else chain.verify(s.f)[0] >= 6)
if __name__ == '__main__': unittest.main()
