"""Tests for js/explain.json, the glossary behind the click-to-open explanations.
Run: python3 -m unittest discover -s tests -q"""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
G = json.loads((ROOT / 'js/explain.json').read_text(encoding='utf-8'))
TERMS = G['terms']


def pattern(t):
    return re.compile(r'(?<![\w-])(?:%s)(?![\w-])' % t['re'])


class Glossary(unittest.TestCase):
    def test_ids_unique(self):
        ids = [t['id'] for t in TERMS]
        self.assertEqual(len(ids), len(set(ids)))

    def test_both_languages_complete_and_short(self):
        for t in TERMS:
            for lang in ('en', 'el'):
                with self.subTest(term=t['id'], lang=lang):
                    title, what, tip = t[lang]
                    self.assertTrue(title and what and tip)
                    self.assertLessEqual(len(what.split()), 60)
                    self.assertLessEqual(len(tip.split()), 32)
                    self.assertNotRegex(what + tip, r'[<>]')
            self.assertRegex(t['el'][1], r'[α-ω]')
            self.assertNotRegex(t['en'][1] + t['en'][2], r'[α-ω]')

    def test_links_exist(self):
        no_el = set(G['no_el'])
        for t in TERMS:
            with self.subTest(term=t['id']):
                self.assertTrue((ROOT / f"writeups/{t['post']}.html").is_file())
                self.assertEqual((ROOT / f"writeups/{t['post']}-el.html").is_file(), t['post'] not in no_el)

    def test_every_term_occurs_in_some_post(self):
        text = '\n'.join(p.read_text(encoding='utf-8') for p in (ROOT / 'writeups').glob('*.html'))
        for t in TERMS:
            with self.subTest(term=t['id']):
                self.assertRegex(text, pattern(t))

    def test_no_false_friends(self):
        by = {t['id']: pattern(t) for t in TERMS}
        for tid, text in (('trunk', 'a SIP trunk from the provider'), ('dhcp', 'DHCP snooping'), ('dhcp', 'DHCPv6'), ('vlan', 'native VLAN'),
                          ('stateful', 'stateful DHCPv6'), ('poe', 'PPPoE'), ('nat', 'NAT64'), ('nat', 'signature'), ('span', 'a long span of time'),
                          ('arp', 'ARP inspection'), ('acl', 'ORACLE'), ('hairpin', 'traffic does not hairpin through the hub')):
            with self.subTest(term=tid, text=text):
                self.assertNotRegex(text, by[tid])


if __name__ == '__main__':
    unittest.main()
