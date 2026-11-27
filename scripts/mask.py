#!/usr/bin/env python3
"""mask.py: the Nullhawk boundary masker.

Redacts secret-shaped strings and known-sensitive tokens from text. Pure standard
library. Use it as a function or as a stdin/stdout filter.

Masking is a boundary property. Raw evidence (raw.md, proof directories, fixtures) keeps
the real value so a verifier can execute it. Everything that crosses a boundary (chat,
tool stdout, out.md, reports, commit messages) goes through this file first.

Masked form: a few leading and trailing characters plus the length, nothing more.
    AKIAABCDEFGHIJKLMNOP  ->  AKIA...OP[len=20]

Usage:
    python3 -I scripts/mask.py < raw.md > out.md
    python3 -I scripts/mask.py FILE [FILE...]            # masked text to stdout
    python3 -I scripts/mask.py --known tokens.txt < in   # also redact these literal strings
    python3 -I scripts/mask.py --check < in              # no output; exit 1 if anything would be masked
    python3 -I scripts/mask.py --report < in > out       # hit counts per rule on stderr

Known-sensitive tokens: one literal per line (blank lines and lines starting with # are
ignored, minimum length 4). Pass --known more than once, or set NULLHAWK_MASK_TOKENS to a
file path. Put real engagement strings here (client hostnames, internal usernames, account
ids) so they never reach a transcript.

Library:
    from mask import mask, mask_with_stats
    clean = mask(text, known=["acme-internal"])

Exit codes: 0 ok, 1 --check found something, 2 usage or read error.

This masker errs toward redacting. A generic key=value rule will occasionally hide a
harmless value such as a token count. That is the intended trade: a false hit costs a
re-read of raw.md, a missed secret costs a leak.
"""
import os
import re
import sys

_MARK = "[len="


def _fmt(value):
    n = len(value)
    if n <= 8:
        return "***%s%d]" % (_MARK, n)
    if n < 12:
        return "%s...%s%s%d]" % (value[:2], value[-1:], _MARK, n)
    return "%s...%s%s%d]" % (value[:4], value[-2:], _MARK, n)


# (name, compiled regex, group index to mask, 0 means the whole match)
_RULES = [
    ("private-key-block",
     re.compile(r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----.*?"
                r"-----END [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----", re.S), 0),
    ("auth-header",
     re.compile(r"(?im)^(\s*(?:authorization|proxy-authorization|x-api-key|x-auth-token|"
                r"cookie|set-cookie)\s*:\s*)(\S.*)$"), 2),
    ("aws-access-key",
     re.compile(r"\b(?:AKIA|ASIA|AGPA|AIDA|AROA|ANPA)[0-9A-Z]{16}\b"), 0),
    ("github-token",
     re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9]{30,255}|github_pat_[A-Za-z0-9_]{50,255})\b"), 0),
    ("gitlab-token", re.compile(r"\bglpat-[A-Za-z0-9_-]{20,}\b"), 0),
    ("slack-token", re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}\b"), 0),
    ("stripe-key", re.compile(r"\b[sr]k_(?:live|test)_[A-Za-z0-9]{16,}\b"), 0),
    ("google-api-key", re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b"), 0),
    ("sk-style-key", re.compile(r"\bsk-(?:[a-z]+-)?[A-Za-z0-9_-]{20,}\b"), 0),
    ("jwt",
     re.compile(r"\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b"), 0),
    ("bearer", re.compile(r"(?i)\b(bearer\s+)([A-Za-z0-9._~+/=-]{20,})"), 2),
    ("url-credentials",
     re.compile(r"\b([a-z][a-z0-9+.-]*://[^\s:/@]+:)([^\s@/]{3,})(?=@)", re.I), 2),
    ("key-value-secret",
     re.compile(r"(?i)(\b[\w.-]*(?:pass(?:word|wd)?|pwd|secret|token|api[_-]?key|"
                r"access[_-]?key|private[_-]?key|client[_-]?secret|credential)s?[\w.-]*"
                r"[\"']?\s*[:=]\s*[\"']?)([^\s\"'<>,;&)]{6,})"), 2),
]


def _load_known(paths):
    out = []
    for p in paths:
        try:
            with open(p, "r", encoding="utf-8", errors="replace") as fh:
                for line in fh:
                    s = line.strip()
                    if s and not s.startswith("#") and len(s) >= 4:
                        out.append(s)
        except OSError as exc:
            raise SystemExit("mask.py: cannot read known-tokens file %s: %s" % (p, exc))
    return out


def mask_with_stats(text, known=()):
    """Return (masked_text, {rule_name: hit_count})."""
    stats = {}

    def bump(name):
        stats[name] = stats.get(name, 0) + 1

    # Known tokens first, longest first so a long token is not split by a short one.
    for tok in sorted({k for k in known if k and len(k) >= 4}, key=len, reverse=True):
        if tok in text:
            stats["known-token"] = stats.get("known-token", 0) + text.count(tok)
            text = text.replace(tok, _fmt(tok))

    for name, rx, grp in _RULES:
        def repl(m, name=name, grp=grp):
            target = m.group(0) if grp == 0 else m.group(grp)
            if _MARK in target:  # already masked, keep the pass idempotent
                return m.group(0)
            bump(name)
            if name == "private-key-block":
                return "[private key block %s%d]" % (_MARK, len(target))
            masked = _fmt(target)
            if grp == 0:
                return masked
            s, e = m.span(grp)
            ms = m.start(0)
            return m.group(0)[: s - ms] + masked + m.group(0)[e - ms:]
        text = rx.sub(repl, text)
    return text, stats


def mask(text, known=()):
    """Pure function: return text with secret-shaped strings redacted."""
    return mask_with_stats(text, known)[0]


def _main(argv):
    known_files, files, check, report = [], [], False, False
    env_tokens = os.environ.get("NULLHAWK_MASK_TOKENS")
    if env_tokens:
        known_files.append(env_tokens)
    it = iter(argv)
    for a in it:
        if a == "--known":
            try:
                known_files.append(next(it))
            except StopIteration:
                print("mask.py: --known needs a file", file=sys.stderr)
                return 2
        elif a == "--check":
            check = True
        elif a == "--report":
            report = True
        elif a in ("-h", "--help"):
            print(__doc__)
            return 0
        elif a.startswith("-") and a != "-":
            print("mask.py: unknown option %s" % a, file=sys.stderr)
            return 2
        else:
            files.append(a)

    known = _load_known([p for p in known_files if os.path.exists(p) or p != env_tokens])
    chunks = []
    if files:
        for p in files:
            try:
                with open(p, "r", encoding="utf-8", errors="replace") as fh:
                    chunks.append(fh.read())
            except OSError as exc:
                print("mask.py: %s" % exc, file=sys.stderr)
                return 2
    else:
        chunks.append(sys.stdin.buffer.read().decode("utf-8", errors="replace"))

    total = {}
    out = []
    for c in chunks:
        m, st = mask_with_stats(c, known)
        out.append(m)
        for k, v in st.items():
            total[k] = total.get(k, 0) + v

    if check:
        n = sum(total.values())
        if n:
            print("mask.py: %d secret-shaped value(s): %s" % (n, ", ".join(sorted(total))),
                  file=sys.stderr)
            return 1
        return 0
    sys.stdout.write("".join(out))
    if report:
        for k in sorted(total):
            print("mask.py: %s=%d" % (k, total[k]), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(_main(sys.argv[1:]))
