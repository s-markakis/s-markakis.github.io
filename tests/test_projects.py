"""The projects page falls back to a static list when the GitHub API is
rate-limited; a pinned repo missing from that list silently disappears."""
import re
import unittest
from pathlib import Path

SRC = (Path(__file__).resolve().parent.parent / 'js' / 'projects.js').read_text(encoding='utf-8')


def names(const):
    return re.findall(r"'([^']+)'", re.search(rf'const {const} = \[(.*?)\];', SRC, re.S).group(1))


FALLBACK = re.findall(r"^\s*\{ name: '([^']+)'", SRC, re.M)


class Featured(unittest.TestCase):
    def test_every_pin_has_a_fallback_entry(self):
        self.assertTrue(names('FEATURED'))
        self.assertEqual([n for n in names('FEATURED') if n not in FALLBACK], [])

    def test_no_duplicate_pins_or_fallbacks(self):
        for lst in (names('FEATURED'), FALLBACK):
            self.assertEqual(len(lst), len(set(lst)))

    def test_pins_are_not_excluded(self):
        self.assertFalse(set(names('FEATURED')) & set(names('EXCLUDE')))


if __name__ == '__main__':
    unittest.main()
