"""Written before bp7.py. Vectors are RFC 9173, Appendix A.1; the rest is behaviour under a link that breaks."""
import unittest, tempfile, threading, time, socket, os, pathlib, sys
sys.dont_write_bytecode = True
import bp7
PRIMARY = bytes.fromhex('88070000820282010282028202018202820201820018281a000f4240')
PAYLOAD = bytes.fromhex('85010100005823526561647920746f2067656e657261746520612033322d62797465207061796c6f6164')
class Cutter(threading.Thread):
    """TCP proxy: each entry of `plan` is how many bytes from the client pass before the cable is cut; None = never."""
    def __init__(s, port, plan, eat_ack=0, delay=0):
        super().__init__(daemon=True); s.to, s.plan, s.eat, s.delay = port, list(plan), eat_ack, delay
        s.l = socket.create_server(('127.0.0.1', 0)); s.port = s.l.getsockname()[1]; s.tries = 0; s.start()
    def run(s):
        while True:
            c, _ = s.l.accept(); s.tries += 1; lim = s.plan.pop(0) if s.plan else None; u = socket.create_connection(('127.0.0.1', s.to)); n = 0
            def back():
                try:
                    while (d := u.recv(4096)):
                        if s.eat: s.eat -= 1; break
                        time.sleep(s.delay); c.sendall(d)
                except OSError: pass
                for k in (c, u):
                    try: k.shutdown(2)
                    except OSError: pass
            threading.Thread(target=back, daemon=True).start()
            try:
                while (d := c.recv(1000)):
                    time.sleep(s.delay)
                    if lim is not None and n + len(d) > lim: u.sendall(d[:lim - n]); break
                    n += len(d); u.sendall(d)
                if lim is not None: c.close(); u.close()
            except OSError: pass
class T(unittest.TestCase):
    def setUp(s): s.d = pathlib.Path(tempfile.mkdtemp()); s.moon, s.earth = bp7.Node(s.d/'moon', 1), bp7.Node(s.d/'earth', 2); s.srv = s.earth.serve('127.0.0.1', 0); s.port = s.srv.getsockname()[1]
    def tearDown(s): s.srv.close()
    def test_rfc_primary(s): s.assertEqual(bp7.primary(dst=(1, 2), src=(2, 1), report=(2, 1), created=(0, 40), life=1000000, flags=0, crc=False), PRIMARY)
    def test_rfc_payload(s): s.assertEqual(bp7.payload(b'Ready to generate a 32-byte payload', crc=False), PAYLOAD)
    def test_round_trip(s): b = bp7.bundle((2, 7), (1, 1), b'x' * 70000, 60, (5, 6)); s.assertEqual(bp7.parse(b)['data'], b'x' * 70000); s.assertEqual(bp7.parse(b)['dst'], (2, 7))
    def test_every_flipped_byte_is_refused(s):
        b = bp7.bundle((2, 7), (1, 1), b'open valve 3', 60)
        for i in range(len(b)):
            with s.assertRaises(bp7.Bad, msg=i): bp7.parse(b[:i] + bytes([b[i] ^ 1]) + b[i+1:])
    def test_truncated_and_trailing(s):
        b = bp7.bundle((2, 7), (1, 1), b'abc', 60)
        for i in range(len(b)):
            with s.assertRaises(bp7.Bad): bp7.parse(b[:i])
        with s.assertRaises(bp7.Bad): bp7.parse(b + b'\0')
    def test_huge_length_is_refused_without_allocating(s):
        with s.assertRaises(bp7.Bad): bp7.parse(b'\x9f\x5b' + b'\xff' * 8)
    def test_deep_nesting_is_refused(s):
        with s.assertRaises(bp7.Bad): bp7.parse(b'\x9f' + b'\x81' * 100000)
    def test_delivery(s): s.moon.put((2, 7), b'hello', 60); s.assertEqual(s.moon.flush('127.0.0.1', s.port), 1); s.assertEqual([x['data'] for x in s.earth.inbox()], [b'hello']); s.assertEqual(s.moon.waiting(), 0)
    def test_no_link_keeps_everything(s): s.moon.put((2, 7), b'a', 60); s.moon.put((2, 7), b'b', 60); s.assertEqual(s.moon.flush('127.0.0.1', 1, timeout=1), 0); s.assertEqual(s.moon.waiting(), 2)
    def test_restart_keeps_everything(s): s.moon.put((2, 7), b'a', 60); s.assertEqual(bp7.Node(s.d/'moon', 1).waiting(), 1)
    def test_cut_in_the_middle(s):
        s.moon.put((2, 7), b'm' * 50000, 60); p = Cutter(s.port, [0, 3, 20000]); n = 0
        for _ in range(3): s.assertEqual(s.moon.flush('127.0.0.1', p.port, timeout=2), 0); s.assertEqual(s.moon.waiting(), 1)
        s.assertEqual(s.earth.inbox(), []); s.assertEqual(s.moon.flush('127.0.0.1', p.port, timeout=2), 1); s.assertEqual(len(s.earth.inbox()), 1)
    def test_lost_ack_is_not_delivered_twice(s):
        s.moon.put((2, 7), b'once', 60); p = Cutter(s.port, [], eat_ack=1); s.assertEqual(s.moon.flush('127.0.0.1', p.port, timeout=2), 0); s.assertEqual(s.moon.waiting(), 1)
        s.assertEqual(s.moon.flush('127.0.0.1', p.port, timeout=2), 1); s.assertEqual(len(s.earth.inbox()), 1)
    def test_moon_delay(s):
        s.moon.put((2, 7), b'far', 60); p = Cutter(s.port, [], delay=1.28); s.assertEqual(s.moon.flush('127.0.0.1', p.port, timeout=2), 0); s.assertEqual(s.moon.flush('127.0.0.1', p.port, timeout=10), 1); s.assertEqual(len(s.earth.inbox()), 1)
    def test_expired_is_dropped_not_sent(s): s.moon.put((2, 7), b'stale', 0); time.sleep(.01); s.assertEqual(s.moon.flush('127.0.0.1', s.port), 0); s.assertEqual(s.moon.waiting(), 0); s.assertEqual(s.earth.inbox(), [])
    def test_priority(s):
        s.moon.put((2, 7), b'science', 60, urgent=False); s.moon.put((2, 7), b'alarm', 60, urgent=True); s.moon.flush('127.0.0.1', s.port); s.assertEqual([x['data'] for x in s.earth.inbox()], [b'alarm', b'science'])
    def test_wrong_node_is_refused(s): s.moon.put((9, 7), b'lost', 60); s.assertEqual(s.moon.flush('127.0.0.1', s.port), 0); s.assertEqual(s.moon.waiting(), 1); s.assertEqual(s.earth.inbox(), [])
    def test_a_refused_bundle_does_not_block_the_next(s): s.moon.put((9, 7), b'nobody', 60, urgent=True); s.moon.put((2, 7), b'fine', 60); s.assertEqual(s.moon.flush('127.0.0.1', s.port), 1); s.assertEqual([x['data'] for x in s.earth.inbox()], [b'fine']); s.assertEqual(s.moon.waiting(), 1)
    def test_too_big_is_refused_at_the_door(s):
        c = socket.create_connection(('127.0.0.1', s.port)); c.sendall((1 << 30).to_bytes(4, 'big')); c.settimeout(5); s.assertEqual(c.recv(1), b''); c.close()
class Format(unittest.TestCase):
    """What another implementation would see. Our own reader agreeing with our own writer proves nothing here."""
    def craft(s, p=None, d=None):
        """A well-sealed bundle with some fields replaced."""
        P = [7, 0, 2, [2, [2, 7]], [2, [1, 1]], [2, [1, 1]], [int((time.time() - 946684800) * 1000), 1], 60000, 0]; D = [1, 1, 0, 2, b'x', 0]
        for k, v in (p or {}).items(): P[k] = v
        for k, v in (d or {}).items(): D[k] = v
        return b'\x9f' + bp7.seal(P, True) + bp7.seal(D, True) + b'\xff'
    def test_crc32c_check_value(s): s.assertEqual(bp7.crc32c(b'123456789').hex(), 'e3069283')
    def test_cbor_borders(s):
        for v, h in ((0, '00'), (23, '17'), (24, '1818'), (255, '18ff'), (256, '190100'), (65535, '19ffff'), (65536, '1a00010000'), (1 << 32, '1b0000000100000000'), (b'', '40'), ([], '80')): s.assertEqual(bp7.cbor(v).hex(), h); s.assertEqual(bp7.item(bytes.fromhex(h), 0), (v, len(h)//2))
    def test_longer_than_needed_is_refused(s):
        for h in ('1817', '1900ff', '1a0000ffff', '1b00000000ffffffff'):
            with s.assertRaises(bp7.Bad, msg=h): bp7.item(bytes.fromhex(h), 0)
    def test_other_kinds_and_cut_numbers_are_refused(s):
        for h in ('20', '60', 'a0', 'c0', 'f5', 'fb', '1c', '1f', '18', '19ff', '1a0000', '1affffff', '1bffffffffffffff', '', '41', '81'):
            with s.assertRaises(bp7.Bad, msg=h): bp7.item(bytes.fromhex(h), 0)
    def test_crafted_is_good(s): s.assertEqual(bp7.parse(s.craft())['data'], b'x')
    def test_dtn_time_starts_in_2000(s): s.assertEqual(bp7.parse(s.craft({6: [0, 1], 7: 86400000}))['dies'], time.mktime((2000, 1, 2, 0, 0, 0, 0, 0, 0)) - time.timezone); s.assertAlmostEqual(bp7.parse(bp7.bundle((2, 7), (1, 1), b'x', 60))['dies'], time.time() + 60, delta=2)
    def test_well_sealed_but_wrong(s):
        for p, d in (({0: 6}, 0), ({2: 1}, 0), ({3: [1, [2, 7]]}, 0), ({4: [1, [1, 1]]}, 0), ({3: [2, [2]]}, 0), ({4: [2, [1, 1, 1]]}, 0), ({3: [2, [b'2', 7]]}, 0), ({7: b'x'}, 0), ({3: 5}, 0), (0, {0: 2}), (0, {1: 2}), (0, {2: 1}), (0, {3: 1})):
            with s.subTest(p=p, d=d), s.assertRaises(bp7.Bad): bp7.parse(s.craft(p or None, d or None))
    def test_only_the_owner_can_read_the_mail(s): d = pathlib.Path(tempfile.mkdtemp())/'n'; bp7.Node(d, 1); s.assertEqual({(d/x).stat().st_mode & 0o777 for x in ('out', 'in', 'seen')}, {0o700})
class Relay(unittest.TestCase):
    """A laptop (3) leaves mail for Earth (2) at the habitat's node (1)."""
    def setUp(s):
        s.d = pathlib.Path(tempfile.mkdtemp()); s.lap, s.hab, s.earth = bp7.Node(s.d/'lap', 3), bp7.Node(s.d/'hab', 1, relay={2}), bp7.Node(s.d/'earth', 2)
        s.a, s.b = s.hab.serve('127.0.0.1', 0), s.earth.serve('127.0.0.1', 0); s.ap, s.bp = s.a.getsockname()[1], s.b.getsockname()[1]
    def tearDown(s): s.a.close(); s.b.close()
    def test_mail_waits_in_the_habitat_and_then_goes(s):
        s.lap.put((2, 1), b'home', 60); s.assertEqual(s.lap.flush('127.0.0.1', s.ap), 1); s.assertEqual((s.lap.waiting(), s.hab.waiting(), len(s.hab.inbox())), (0, 1, 0))
        s.assertEqual(s.hab.flush('127.0.0.1', s.bp), 1); s.assertEqual([(x['src'], x['data']) for x in s.earth.inbox()], [((3, 1), b'home')])
    def test_only_named_nodes(s): s.lap.put((9, 1), b'x', 60); s.assertEqual(s.lap.flush('127.0.0.1', s.ap), 0); s.assertEqual((s.lap.waiting(), s.hab.waiting()), (1, 0))
    def test_same_mail_twice_is_queued_once(s): b = bp7.bundle((2, 1), (3, 1), b'x', 60); s.hab.accept(b); s.hab.accept(b); s.assertEqual(s.hab.waiting(), 1)
    def test_expired_mail_is_refused(s):
        with s.assertRaises(bp7.Bad): s.hab.accept(bp7.bundle((2, 1), (3, 1), b'x', 60, (0, 1)))
        s.assertEqual(s.hab.waiting(), 0)
if __name__ == '__main__': unittest.main()
