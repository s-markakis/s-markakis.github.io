#!/usr/bin/env python3
"""Tests for check_leaks.py — run: python3 -m unittest discover -s tests -q
Each case builds a throwaway site tree in a temp dir; the real repo is never scanned."""
import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHECK = os.path.join(ROOT, "check_leaks.py")
JWT = "eyJhbGciOiJIUzI1NiJ9" + ".eyJzdWIiOiJ0ZXN0LWZpeHR1cmUifQ" + ".c2lnbmF0dXJlLWZha2UtZml4dHVyZQ"  # synthetic
AWS = "AKIA" + "FAKEFIXTURE00000"                                                          # synthetic
PEM = "-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAAB\n-----END OPENSSH PRIVATE KEY-----"


class LeakCheck(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="leakcheck-")
        self.addCleanup(subprocess.run, ["rm", "-rf", self.d])
        os.makedirs(os.path.join(self.d, "writeups"))

    def page(self, body, name="writeups/post.html"):
        p = os.path.join(self.d, name)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8") as f:
            f.write(f"<html><body><pre>{body}</pre></body></html>\n")

    def allow(self, text):
        with open(os.path.join(self.d, ".leakcheck-allow"), "w") as f:
            f.write(text)

    def run_check(self):
        r = subprocess.run([sys.executable, CHECK, self.d], capture_output=True, text=True)
        return r.returncode, r.stdout + r.stderr

    # ── IPs ──
    def test_clean_tree_passes(self):
        self.page("ping 10.10.11.5 and 192.168.1.1 then 203.0.113.47 and 100.64.0.1")
        rc, out = self.run_check()
        self.assertEqual(rc, 0, out)

    def test_public_ip_fails_with_location(self):
        self.page("line one\ncurrent-endpoint-address=45.33.32.156 current-endpoint-port=41922")
        rc, out = self.run_check()
        self.assertEqual(rc, 1, out)
        self.assertIn("writeups/post.html:2", out)
        self.assertIn("45.33.32.156", out)

    def test_doc_private_cgnat_loopback_never_flagged(self):
        self.page("192.0.2.1 198.51.100.9 203.0.113.1 10.0.0.1 172.16.0.1 100.64.1.1 127.0.0.1 169.254.1.1")
        self.assertEqual(self.run_check()[0], 0)

    def test_dotted_oid_is_not_an_ip(self):
        self.page("snmpset ... 1.3.6.1.4.1.9.9.96.1.1.1.1.2.111 i 1")
        rc, out = self.run_check()
        self.assertEqual(rc, 0, out)

    def test_allowlisted_ip_passes_reason_required(self):
        self.page("dig example.com -> 93.184.216.34")
        self.allow("93.184.216.34  example.com, used as the canonical demo host\n")
        self.assertEqual(self.run_check()[0], 0)
        self.allow("93.184.216.34\n")
        rc, out = self.run_check()
        self.assertEqual(rc, 2, out)
        self.assertIn("reason", out)

    # ── keys / tokens / flags ──
    def test_pem_private_key_with_body_fails(self):
        self.page(PEM)
        rc, out = self.run_check()
        self.assertEqual(rc, 1, out)
        self.assertIn("private key", out)
        self.assertNotIn("b3BlbnNzaC1", out)          # never echo the secret itself

    def test_pem_header_mentioned_in_prose_passes(self):
        self.page("The file starts with -----BEGIN OPENSSH PRIVATE KEY----- and you must never share it.")
        self.assertEqual(self.run_check()[0], 0)

    def test_jwt_and_aws_fail_without_echoing(self):
        self.page(f"Authorization: Bearer {JWT}\nkey {AWS}")
        rc, out = self.run_check()
        self.assertEqual(rc, 1, out)
        self.assertIn("JWT", out)
        self.assertIn("AWS", out)
        self.assertNotIn(JWT, out)
        self.assertNotIn(AWS, out)

    def test_htb_flag_fails_redacted_passes(self):
        self.page("cat /home/user/user.txt\n" + "cat root.txt " + "0123456789abcdef" * 2)
        rc, out = self.run_check()
        self.assertEqual(rc, 1, out)
        self.assertIn("flag", out)
        self.page("cat user.txt\n[redacted — user flag]")
        self.assertEqual(self.run_check()[0], 0)

    # ── scope ──
    def test_pagefind_and_untracked_build_output_skipped(self):
        self.page("45.33.32.156", name="pagefind/fragment/x.html")
        self.assertEqual(self.run_check()[0], 0)

    def test_scans_txt_json_xml_too(self):
        for name in ("writeups/configs/a.txt", "posts.json", "feed.xml"):
            self.setUp()
            self.page("peer 45.33.32.156", name=name)
            self.assertEqual(self.run_check()[0], 1, name)

    def test_loot_path_in_tree_fails(self):
        self.page("nothing", name="ghostlink_loot/creds.html")
        rc, out = self.run_check()
        self.assertEqual(rc, 1, out)
        self.assertIn("loot", out)

    # ── regression ──
    def test_regression_wireguard_endpoint(self):
        """Shape of the real leak found 2026-11-27 (live `peers print` endpoint); the test IP is
        scanme.nmap.org's, never the original."""
        self.page('current-endpoint-address=45.33.32.156 current-endpoint-port=41922')
        self.assertEqual(self.run_check()[0], 1)
        self.page('current-endpoint-address=203.0.113.47 current-endpoint-port=41922')
        self.assertEqual(self.run_check()[0], 0)


if __name__ == "__main__":
    unittest.main()
