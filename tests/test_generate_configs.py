"""generate-configs.py on a one-vendor explorer: a file for that vendor, none for the other."""
import json, subprocess, sys, tempfile, unittest
from pathlib import Path
SCRIPT = Path(__file__).resolve().parent.parent / 'generate-configs.py'


class OneVendor(unittest.TestCase):
    def run_on(self, frag):
        d = Path(tempfile.mkdtemp())
        (d / 'writeups').mkdir()
        data = {'steps': [], 'devices': {'r1': 'R1'}, 'configs': {'r1': [{'step': 1, 'title': 'Start', **frag}]}}
        (d / 'writeups/build-x.html').write_text(
            f'<title>X</title><script id="bx-data" data-full="1">{json.dumps(data)}</script>')
        r = subprocess.run([sys.executable, SCRIPT], cwd=d, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return {p.name: p.read_text() for p in (d / 'writeups/configs').iterdir()}

    def test_mikrotik_only(self):
        out = self.run_on({'mikrotik': '/ip address print'})
        self.assertEqual(list(out), ['build-x-mikrotik.rsc'])
        self.assertIn('/ip address print', out['build-x-mikrotik.rsc'])

    def test_cisco_only(self):
        self.assertEqual(list(self.run_on({'cisco': 'show ip route'})), ['build-x-cisco.txt'])

    def test_both(self):
        self.assertEqual(len(self.run_on({'mikrotik': 'a', 'cisco': 'b'})), 2)


if __name__ == '__main__':
    unittest.main()
