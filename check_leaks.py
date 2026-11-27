#!/usr/bin/env python3
"""Leak check — things that must never reach the public site. Exits non-zero on any hit.
Run locally before pushing, and in CI (after check_site.py).

Fails on, in published content (*.html *.txt *.md *.json *.xml *.js):
  * a public IPv4 that isn't in .leakcheck-allow (every entry needs a reason) — pasted live
    `print` output is how a real address slipped in once (mikrotik-wireguard, 2026-11-27);
    documentation / private / CGNAT / loopback / multicast ranges never count;
  * a PEM private key with a body, a JWT, an AWS access-key id;
  * an HTB flag (32 hex on a line that mentions user.txt / root.txt) — publish as [redacted];
  * any file under a path containing "loot".
Secrets are reported by kind and location only, never echoed.
Usage: python3 check_leaks.py [site-root]      exit 0 clean · 1 leaks · 2 bad allowlist
"""
import html
import ipaddress
import os
import re
import sys

EXTS = (".html", ".txt", ".md", ".json", ".xml", ".js")
SKIP_DIRS = {".git", "pagefind", "node_modules", "tests", "__pycache__"}
# Not preceded by a digit or dot, not followed by ".<digit>" — so SNMP OIDs (1.3.6.1.4.1…) don't
# count, but an address ending a sentence ("…at 94.66.58.121.") still does.
IP = re.compile(r"(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?!\.?\d)")
SECRETS = [
    ("PEM private key", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----\s*[A-Za-z0-9+/=]{40,}")),
    ("JWT", re.compile(r"\beyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]{10,}")),
    ("AWS access-key id", re.compile(r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b")),
]
FLAG_LINE = re.compile(r"\b(?:user|root)\.txt\b", re.I)
HEX32 = re.compile(r"\b[0-9a-f]{32}\b")


def load_allow(root):
    allow, errors = {}, []
    path = os.path.join(root, ".leakcheck-allow")
    if not os.path.exists(path):
        return allow, errors
    for n, line in enumerate(open(path, encoding="utf-8"), 1):
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        ip, _, reason = line.partition(" ")
        try:
            ipaddress.ip_address(ip)
        except ValueError:
            errors.append(f".leakcheck-allow:{n}: not an IP: {ip!r}")
            continue
        if not reason.strip():
            errors.append(f".leakcheck-allow:{n}: {ip} has no reason — say why it's safe to publish")
            continue
        allow[ip] = reason.strip()
    return allow, errors


def public(ip_text):
    try:
        ip = ipaddress.ip_address(ip_text)
    except ValueError:
        return False
    return ip.is_global and not ip.is_multicast


def scan_text(rel, text, allow):
    hits = []
    for n, line in enumerate(text.splitlines(), 1):
        line = html.unescape(line)
        for m in IP.finditer(line):
            if public(m.group(0)) and m.group(0) not in allow:
                hits.append(f"{rel}:{n}: public IPv4 {m.group(0)} — use 192.0.2.x/198.51.100.x/203.0.113.x, "
                            "or add it to .leakcheck-allow with a reason")
        for kind, rx in SECRETS:
            if rx.search(line):
                hits.append(f"{rel}:{n}: {kind}")
        if FLAG_LINE.search(line) and HEX32.search(line):
            hits.append(f"{rel}:{n}: HTB flag — publish it as [redacted — user/root flag]")
    for kind, rx in SECRETS[:1]:                  # PEM bodies usually start on the next line
        if rx.search(text) and not any(kind in h for h in hits):
            hits.append(f"{rel}: {kind}")
    return hits


def scan(root):
    allow, errors = load_allow(root)
    hits = []
    for dp, dns, fns in os.walk(root):
        dns[:] = sorted(d for d in dns if d not in SKIP_DIRS and not d.startswith("."))
        for f in sorted(fns):
            rel = os.path.relpath(os.path.join(dp, f), root)
            if f.startswith("._"):
                continue                          # exFAT AppleDouble metadata, never published
            if "loot" in rel.lower():
                hits.append(f"{rel}: file under a 'loot' path — engagement data must never be in this repo")
                continue
            if f.endswith(EXTS):
                with open(os.path.join(dp, f), encoding="utf-8", errors="replace") as fh:
                    hits += scan_text(rel, fh.read(), allow)
    return hits, errors


def main(argv):
    root = argv[1] if len(argv) > 1 else "."
    hits, errors = scan(root)
    for e in errors:
        print(e)
    if errors:
        return 2
    for h in hits:
        print(h)
    print(f"check_leaks: {'OK' if not hits else str(len(hits)) + ' leak(s)'}")
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
