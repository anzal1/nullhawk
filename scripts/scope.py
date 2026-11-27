#!/usr/bin/env python3
"""scope.py: the Nullhawk scope gate.

Loads the scope file and answers one question: is <target> in scope for <mode> (and,
optionally, for <action>). Lane scripts call it before they touch a target. If it says no,
you stop. Standard library only, safe to run as `python3 -I scripts/scope.py ...`.

Usage:
    scope.py is TARGET [MODE] [--action A] [--scope FILE] [--at ISO8601] [--json] [--quiet]
    scope.py check [--scope FILE]      validate the scope file, list problems
    scope.py show  [--scope FILE]      print mode, window, targets, effective actions
    scope.py egress [--scope FILE]     print in-scope hosts as egress-policy lines

Exit codes: 0 in scope (or file valid), 1 out of scope (or file has errors), 2 usage or
load error. Treat anything other than 0 as "do not touch".

Scope file: YAML subset (or JSON). See templates/scope.example.yml. Looked up in order:
--scope, $NULLHAWK_SCOPE, ./scope.yml, <repo root>/scope.yml.

Target forms accepted: host, host:port, URL, IP, CIDR. Pattern forms in the file:
    example.com                exact host only (not subdomains)
    "*.example.com"            any subdomain, not the apex
    203.0.113.0/24             any address in the network
    https://app.example.com/v1/*   host plus path prefix (and scheme/port if given)
out_of_scope always wins over in_scope.

Mode ceilings (what the mode can ever do), then read-only on foreign targets:
    bounty     recon_passive recon_active http_read own_account
    offensive  everything, but only the actions the file lists
    defensive  read-only set plus http_write exploit verify_fix
A target not listed under `full_access` is capped at the read-only set
(recon_passive recon_active http_read own_account) whatever the mode says. That is the
read-only-on-foreign-production rule, enforced as code.
"""
import ipaddress
import json
import os
import re
import sys
from datetime import datetime, timezone
from urllib.parse import urlsplit

MODES = ("bounty", "offensive", "defensive")
READ_ONLY = frozenset({"recon_passive", "recon_active", "http_read", "own_account"})
ACTIONS = READ_ONLY | {"http_write", "exploit", "post_exploit", "dos", "verify_fix"}
CEILING = {
    "bounty": READ_ONLY,
    "offensive": frozenset(ACTIONS),
    "defensive": READ_ONLY | {"http_write", "exploit", "verify_fix"},
}
DEFAULT_ACTIONS = {
    "bounty": frozenset({"recon_passive", "http_read"}),
    "offensive": frozenset({"recon_passive", "recon_active", "http_read", "own_account"}),
    "defensive": frozenset({"recon_passive", "recon_active", "http_read", "verify_fix"}),
}


# --------------------------------------------------------------------------- yaml subset
def _strip_comment(line):
    out, q = [], None
    for i, ch in enumerate(line):
        if q:
            if ch == q:
                q = None
        elif ch in "\"'" and (i == 0 or line[i - 1] in " \t[,:"):
            q = ch
        elif ch == "#" and (i == 0 or line[i - 1] in " \t"):
            break
        out.append(ch)
    return "".join(out).rstrip()


def _split_csv(s):
    parts, cur, q = [], [], None
    for ch in s:
        if q:
            cur.append(ch)
            if ch == q:
                q = None
        elif ch in "\"'":
            q = ch
            cur.append(ch)
        elif ch == ",":
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    parts.append("".join(cur))
    return parts


def _scalar(s):
    s = s.strip()
    if s == "" or s in ("~", "null"):
        return None
    if s[0] in "\"'":
        if len(s) < 2 or s[-1] != s[0]:
            raise ValueError("unterminated quote: %s" % s)
        return s[1:-1]
    if s[0] == "[":
        if s[-1] != "]":
            raise ValueError("unterminated list: %s" % s)
        inner = s[1:-1].strip()
        return [] if not inner else [_scalar(x) for x in _split_csv(inner)]
    if s in ("true", "false"):
        return s == "true"
    if re.fullmatch(r"-?\d+", s):
        return int(s)
    return s


_KEY = re.compile(r"^([^:\s\-\[\"'][^:]*?):(?:\s+(.*))?$")


def _block(lines, i, indent):
    if lines[i][1] == "-" or lines[i][1].startswith("- "):
        items = []
        while i < len(lines) and lines[i][0] == indent and (
                lines[i][1] == "-" or lines[i][1].startswith("- ")):
            rest = lines[i][1][1:].strip()
            if rest == "":
                i += 1
                if i < len(lines) and lines[i][0] > indent:
                    v, i = _block(lines, i, lines[i][0])
                    items.append(v)
                else:
                    items.append(None)
                continue
            if rest[0] not in "\"'[" and re.match(r"^[^\s:]+:(\s|$)", rest):
                raise ValueError("lists of maps are not supported: %s" % rest)
            items.append(_scalar(rest))
            i += 1
        return items, i
    d = {}
    while i < len(lines) and lines[i][0] == indent:
        m = _KEY.match(lines[i][1])
        if not m:
            raise ValueError("cannot parse line: %s" % lines[i][1])
        key, rest = m.group(1).strip(), m.group(2)
        i += 1
        if rest is None or rest == "":
            if i < len(lines) and lines[i][0] > indent:
                v, i = _block(lines, i, lines[i][0])
            elif i < len(lines) and lines[i][0] == indent and (
                    lines[i][1] == "-" or lines[i][1].startswith("- ")):
                v, i = _block(lines, i, indent)
            else:
                v = None
        else:
            v = _scalar(rest)
        d[key] = v
    return d, i


def parse_yaml_subset(text):
    lines = []
    for n, raw in enumerate(text.splitlines(), 1):
        if "\t" in raw[: len(raw) - len(raw.lstrip())]:
            raise ValueError("line %d: tabs are not allowed for indentation" % n)
        s = _strip_comment(raw)
        if s.strip():
            lines.append((len(s) - len(s.lstrip(" ")), s.strip()))
    if not lines:
        return {}
    v, i = _block(lines, 0, lines[0][0])
    if i != len(lines):
        raise ValueError("unexpected indentation near: %s" % lines[i][1])
    return v


def load(path):
    with open(path, "r", encoding="utf-8") as fh:
        text = fh.read()
    data = json.loads(text) if text.lstrip().startswith("{") else parse_yaml_subset(text)
    if not isinstance(data, dict):
        raise ValueError("scope file must be a mapping at the top level")
    return data


def find_scope_path(explicit=None):
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for p in (explicit, os.environ.get("NULLHAWK_SCOPE"), "scope.yml",
              os.path.join(root, "scope.yml")):
        if p and os.path.isfile(p):
            return p
    return None


# --------------------------------------------------------------------------- matching
def _parse_entry(t):
    t = str(t).strip()
    if not t:
        raise ValueError("empty target")
    if "://" not in t:
        try:
            return {"kind": "net", "net": ipaddress.ip_network(t, strict=False)}
        except ValueError:
            pass
    u = urlsplit(t if "://" in t else "//" + t)
    try:
        port = u.port
    except ValueError:
        port = None
    return {"kind": "host", "scheme": u.scheme.lower() or None,
            "host": (u.hostname or "").lower(), "port": port, "path": u.path or ""}


def _ip(host):
    try:
        return ipaddress.ip_address(host)
    except ValueError:
        return None


def _match(pat, tgt):
    if pat["kind"] == "net":
        if tgt["kind"] == "net":
            return (tgt["net"].version == pat["net"].version
                    and tgt["net"].subnet_of(pat["net"]))
        ip = _ip(tgt["host"])
        return ip is not None and ip.version == pat["net"].version and ip in pat["net"]
    if tgt["kind"] == "net":
        return False
    ph, th = pat["host"], tgt["host"]
    if not ph or not th:
        return False
    if ph.startswith("*."):
        if not (th.endswith(ph[1:]) and th != ph[2:]):
            return False
    elif th != ph:
        return False
    if pat["port"] is not None and tgt["port"] is not None and pat["port"] != tgt["port"]:
        return False
    if pat["scheme"] and tgt["scheme"] and pat["scheme"] != tgt["scheme"]:
        return False
    pp = pat["path"]
    if pp not in ("", "/"):
        tp = tgt["path"]
        if tp in ("", "/"):
            return False  # a bare host is broader than a path-scoped entry
        if pp.endswith("*"):
            return tp.startswith(pp[:-1])
        return tp == pp or tp.startswith(pp.rstrip("/") + "/")
    return True


def _entries(scope, key):
    v = scope.get(key) or []
    if isinstance(v, str):
        v = [v]
    return [(str(x), _parse_entry(x)) for x in v]


def _any(entries, tgt):
    for raw, e in entries:
        if _match(e, tgt):
            return raw
    return None


def _parse_time(s):
    s = str(s).strip()
    if s.endswith("Z"):
        s = s[:-1] + "+00:00"
    dt = datetime.fromisoformat(s)
    return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)


def allowed_actions(scope, tgt=None):
    mode = scope.get("mode")
    listed = scope.get("allowed_actions")
    base = set(listed) if listed else set(DEFAULT_ACTIONS.get(mode, ()))
    base &= CEILING.get(mode, frozenset())
    if tgt is not None and _any(_entries(scope, "full_access"), tgt) is None:
        base &= READ_ONLY
    return base


def check(scope, target, mode=None, action=None, now=None):
    """Return (ok, reason, allowed_actions_sorted)."""
    smode = scope.get("mode")
    if smode not in MODES:
        return False, "scope file mode must be one of %s" % ", ".join(MODES), []
    if mode and mode != smode:
        return False, "mode mismatch: scope file is %s, asked for %s" % (smode, mode), []
    try:
        tgt = _parse_entry(target)
    except ValueError as exc:
        return False, str(exc), []
    win = scope.get("window") or {}
    now = now or datetime.now(timezone.utc)
    try:
        if win.get("start") and now < _parse_time(win["start"]):
            return False, "before the authorized window (%s)" % win["start"], []
        if win.get("end") and now > _parse_time(win["end"]):
            return False, "after the authorized window (%s)" % win["end"], []
    except ValueError as exc:
        return False, "bad window time: %s" % exc, []
    hit = _any(_entries(scope, "out_of_scope"), tgt)
    if hit:
        return False, "explicitly out of scope (matches %s)" % hit, []
    hit = _any(_entries(scope, "in_scope"), tgt)
    if not hit:
        return False, "not listed in in_scope", []
    allowed = sorted(allowed_actions(scope, tgt))
    if action:
        if action not in ACTIONS:
            return False, "unknown action %s" % action, allowed
        if action not in allowed:
            return False, "action %s not allowed on this target in %s mode (allowed: %s)" % (
                action, smode, ",".join(allowed) or "none"), allowed
    return True, "in scope (matches %s)" % hit, allowed


def is_in_scope(target, mode=None, scope=None, action=None):
    """Library entry point. Loads the scope file if none is passed. Returns bool."""
    if scope is None:
        p = find_scope_path()
        if not p:
            return False
        scope = load(p)
    return check(scope, target, mode, action)[0]


def validate(scope):
    errs, warns = [], []
    if scope.get("mode") not in MODES:
        errs.append("mode must be one of %s" % ", ".join(MODES))
    if not scope.get("in_scope"):
        errs.append("in_scope is empty: nothing is authorized")
    for key in ("in_scope", "out_of_scope", "full_access"):
        for raw, e in _safe_entries(scope, key, errs):
            if raw in ("*", "*.*", "0.0.0.0/0", "::/0"):
                errs.append("%s entry %s matches everything" % (key, raw))
    for a in scope.get("allowed_actions") or []:
        if a not in ACTIONS:
            warns.append("unknown action in allowed_actions: %s" % a)
        elif scope.get("mode") in CEILING and a not in CEILING[scope["mode"]]:
            warns.append("action %s is above the %s ceiling and will be ignored" % (
                a, scope["mode"]))
    ins = _safe_entries(scope, "in_scope", [])
    for raw, e in _safe_entries(scope, "full_access", []):
        if _any(ins, e) is None:
            warns.append("full_access entry %s is not covered by in_scope" % raw)
    win = scope.get("window") or {}
    for k in ("start", "end"):
        if win.get(k):
            try:
                _parse_time(win[k])
            except ValueError:
                errs.append("window.%s is not ISO 8601: %s" % (k, win[k]))
    if scope.get("mode") in ("offensive", "defensive") and not scope.get("authorization"):
        warns.append("authorization is empty: record the RoE or ownership basis")
    if scope.get("mode") == "offensive" and not scope.get("full_access"):
        warns.append("offensive mode with no full_access: every target stays read-only")
    return errs, warns


def _safe_entries(scope, key, errs):
    try:
        return _entries(scope, key)
    except ValueError as exc:
        errs.append("%s: %s" % (key, exc))
        return []


def egress_lines(scope):
    out = []
    for raw, e in _safe_entries(scope, "in_scope", []):
        ports = str(e["port"]) if e["kind"] == "host" and e["port"] else "80,443"
        host = str(e["net"]) if e["kind"] == "net" else e["host"]
        out.append("scope %s %s" % (host, ports))
    return out


# --------------------------------------------------------------------------- cli
def _usage():
    print(__doc__)
    return 2


def _main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        return _usage()
    cmd, rest = argv[0], argv[1:]
    opts = {"scope": None, "action": None, "at": None, "json": False, "quiet": False}
    pos = []
    it = iter(rest)
    for a in it:
        if a in ("--scope", "--action", "--at", "--mode"):
            try:
                opts[a[2:]] = next(it)
            except StopIteration:
                print("scope.py: %s needs a value" % a, file=sys.stderr)
                return 2
        elif a == "--json":
            opts["json"] = True
        elif a == "--quiet":
            opts["quiet"] = True
        elif a.startswith("-") and len(a) > 1:
            print("scope.py: unknown option %s" % a, file=sys.stderr)
            return 2
        else:
            pos.append(a)

    path = find_scope_path(opts["scope"])
    if not path:
        print("scope.py: no scope file found. Copy templates/scope.example.yml to scope.yml.",
              file=sys.stderr)
        return 2
    try:
        scope = load(path)
    except (OSError, ValueError) as exc:
        print("scope.py: cannot load %s: %s" % (path, exc), file=sys.stderr)
        return 2

    if cmd == "is":
        if not pos:
            return _usage()
        target = pos[0]
        mode = opts.get("mode") or (pos[1] if len(pos) > 1 else None)
        now = None
        if opts["at"]:
            try:
                now = _parse_time(opts["at"])
            except ValueError:
                print("scope.py: bad --at time", file=sys.stderr)
                return 2
        ok, why, allowed = check(scope, target, mode, opts["action"], now)
        if opts["json"]:
            print(json.dumps({"target": target, "in_scope": ok, "reason": why,
                              "mode": scope.get("mode"), "allowed_actions": allowed}))
        elif not opts["quiet"]:
            print(("IN SCOPE: %s [%s] allowed=%s" % (why, scope.get("mode"), ",".join(allowed)))
                  if ok else "OUT OF SCOPE: %s" % why)
        return 0 if ok else 1
    if cmd == "check":
        errs, warns = validate(scope)
        for w in warns:
            print("warn: %s" % w)
        for e in errs:
            print("error: %s" % e)
        print("%s: %d error(s), %d warning(s)" % (path, len(errs), len(warns)))
        return 1 if errs else 0
    if cmd == "show":
        print("file:    %s" % path)
        print("mode:    %s" % scope.get("mode"))
        print("window:  %s" % (scope.get("window") or "none"))
        print("in:      %s" % ", ".join(map(str, scope.get("in_scope") or [])))
        print("out:     %s" % ", ".join(map(str, scope.get("out_of_scope") or [])))
        print("full:    %s" % ", ".join(map(str, scope.get("full_access") or [])))
        print("actions: %s" % ",".join(sorted(allowed_actions(scope))))
        return 0
    if cmd == "egress":
        for line in egress_lines(scope):
            print(line)
        return 0
    return _usage()


if __name__ == "__main__":
    sys.exit(_main(sys.argv[1:]))
