#!/usr/bin/env python3
"""track.py: the Nullhawk ledger tool.

Moves a finding through the lifecycle and keeps the four tracker files consistent.
Standard library only. Run as `python3 -I scripts/track.py ...` from the repo root.

Stages, in order:
    lead -> reproduced -> verified -> proven -> reported -> paid
plus the terminal stage `dropped` (reachable from anywhere, with a reason).

Rules the tool enforces:
  - A stage advances only on evidence: pass --evidence (receipt path, test result, filing id).
  - No skipping and no going backwards unless you pass --force (the move is logged either way).
  - `reported` needs --to (recipient) and --channel. It opens a row in payouts.md.
  - `paid` needs --amount (0 is allowed, it closes the row as no payout).
  - Text written to the trackers is checked with scripts/mask.py --check. If it looks like a
    secret, the write is refused: mask it first.

Usage:
    track.py add --title T --target X [--mode bounty|offensive|defensive] [--severity S]
                 [--evidence E] [--note N]
    track.py advance ID [STAGE] --evidence E [--to R --channel C] [--expected N]
                 [--amount N --currency C] [--note N] [--force]
    track.py list [--stage S]
    track.py show ID
    track.py check                      consistency report, exit 1 on problems
    track.py session [--last TEXT] [--next TEXT]    update trackers/session-state.md

Trackers live in ./trackers or $NULLHAWK_TRACKERS or --trackers DIR:
    findings-checklist.md   one row per finding with its current stage
    progress-ledger.md      append-only event log: every move, who got what, when
    payouts.md              per-finding payout rows (plus program and engagement tables)
    session-state.md        last run and next pickup
"""
import os
import re
import subprocess
import sys
from datetime import datetime, timezone

try:
    import fcntl
except ImportError:  # non-POSIX hosts run without the lock
    fcntl = None

STAGES = ["lead", "reproduced", "verified", "proven", "reported", "paid"]
TERMINAL = ["dropped"]
MODES = ("bounty", "offensive", "defensive")
CHECK_COLS = ["ID", "Title", "Target", "Mode", "Severity", "Stage", "Updated", "Evidence", "Notes"]
LEDGER_COLS = ["Time (UTC)", "Finding", "Move", "Recipient", "Channel", "Evidence", "Note"]
PAY_COLS = ["ID", "Program / vendor", "Pays", "Expected", "Received", "Currency", "Status",
            "Updated"]


class TrackError(Exception):
    pass


def now():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


# --------------------------------------------------------------------------- markdown tables
def _split_row(line):
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|") and not s.endswith("\\|"):
        s = s[:-1]
    return [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", s)]


def _esc(c):
    return str(c if c is not None else "").replace("|", "\\|").replace("\n", " ").strip()


def _join_row(cells):
    return "| " + " | ".join(_esc(c) for c in cells) + " |"


class Doc:
    def __init__(self, path):
        self.path = path
        try:
            with open(path, "r", encoding="utf-8") as fh:
                self.lines = fh.read().split("\n")
        except OSError as exc:
            raise TrackError("cannot read %s (%s). Run from the repo root or set "
                             "NULLHAWK_TRACKERS." % (path, exc))
        self.dirty = False

    def _table(self, cols):
        for i, ln in enumerate(self.lines):
            if ln.lstrip().startswith("|") and _split_row(ln) == cols:
                j = i + 2
                while j < len(self.lines) and self.lines[j].lstrip().startswith("|"):
                    j += 1
                return i, j
        raise TrackError("%s: table with columns %s not found" % (self.path, cols))

    def rows(self, cols):
        i, j = self._table(cols)
        out = []
        for k in range(i + 2, j):
            cells = _split_row(self.lines[k])
            cells += [""] * (len(cols) - len(cells))
            out.append(dict(zip(cols, cells)))
        return out

    def append(self, cols, row):
        i, j = self._table(cols)
        self.lines.insert(j, _join_row([row.get(c, "") for c in cols]))
        self.dirty = True

    def update(self, cols, key_col, key, changes):
        i, j = self._table(cols)
        for k in range(i + 2, j):
            cells = _split_row(self.lines[k])
            cells += [""] * (len(cols) - len(cells))
            row = dict(zip(cols, cells))
            if row[key_col] == key:
                row.update(changes)
                self.lines[k] = _join_row([row[c] for c in cols])
                self.dirty = True
                return True
        return False

    def save(self):
        if not self.dirty:
            return
        tmp = self.path + ".tmp"
        text = "\n".join(self.lines)
        with open(tmp, "w", encoding="utf-8") as fh:
            fh.write(text)
        os.replace(tmp, self.path)


class Locked:
    def __init__(self, d):
        self.path = os.path.join(d, "findings-checklist.md")  # lock the file itself, no stray lock file
        self.fh = None

    def __enter__(self):
        if fcntl and os.path.exists(self.path):
            self.fh = open(self.path, "a")
            fcntl.flock(self.fh, fcntl.LOCK_EX)
        return self

    def __exit__(self, *a):
        if self.fh:
            fcntl.flock(self.fh, fcntl.LOCK_UN)
            self.fh.close()


def _guard(*texts):
    mp = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mask.py")
    body = "\n".join(t for t in texts if t)
    if not body or not os.path.exists(mp):
        return
    p = subprocess.run([sys.executable, "-I", mp, "--check"], input=body, text=True,
                       capture_output=True)
    if p.returncode == 1:
        raise TrackError("refusing to write: the text looks like it contains a secret. "
                         "Mask it first (python3 -I scripts/mask.py).")


# --------------------------------------------------------------------------- commands
class Ctx:
    def __init__(self, tdir):
        self.dir = tdir
        self.check = Doc(os.path.join(tdir, "findings-checklist.md"))
        self.ledger = Doc(os.path.join(tdir, "progress-ledger.md"))
        self.pay = None

    def payouts(self):
        if self.pay is None:
            self.pay = Doc(os.path.join(self.dir, "payouts.md"))
        return self.pay

    def save(self):
        for d in (self.check, self.ledger, self.pay):
            if d:
                d.save()

    def finding(self, fid):
        for r in self.check.rows(CHECK_COLS):
            if r["ID"] == fid:
                return r
        raise TrackError("no finding %s in findings-checklist.md" % fid)


def cmd_add(ctx, a):
    title, target = a.get("title"), a.get("target")
    if not title or not target:
        raise TrackError("add needs --title and --target")
    mode = a.get("mode") or "bounty"
    if mode not in MODES:
        raise TrackError("--mode must be one of %s" % ", ".join(MODES))
    _guard(title, target, a.get("evidence"), a.get("note"))
    nums = [int(m.group(1)) for r in ctx.check.rows(CHECK_COLS)
            if (m := re.fullmatch(r"NH-(\d+)", r["ID"]))]
    fid = "NH-%04d" % (max(nums, default=0) + 1)
    ts = now()
    ctx.check.append(CHECK_COLS, {"ID": fid, "Title": title, "Target": target, "Mode": mode,
                                  "Severity": a.get("severity") or "unrated", "Stage": "lead",
                                  "Updated": ts, "Evidence": a.get("evidence") or "",
                                  "Notes": a.get("note") or ""})
    ctx.ledger.append(LEDGER_COLS, {"Time (UTC)": ts, "Finding": fid, "Move": "-> lead",
                                    "Evidence": a.get("evidence") or "",
                                    "Note": a.get("note") or title})
    print(fid)


def cmd_advance(ctx, a, pos):
    if not pos:
        raise TrackError("advance needs a finding id")
    fid = pos[0]
    row = ctx.finding(fid)
    cur = row["Stage"]
    force = bool(a.get("force"))
    stage = pos[1] if len(pos) > 1 else None
    if stage is None:
        if cur not in STAGES or cur == STAGES[-1]:
            raise TrackError("%s is at %s, nothing to advance to" % (fid, cur))
        stage = STAGES[STAGES.index(cur) + 1]
    if stage not in STAGES + TERMINAL:
        raise TrackError("stage must be one of %s" % ", ".join(STAGES + TERMINAL))
    if cur in TERMINAL and not force:
        raise TrackError("%s is %s; use --force to reopen" % (fid, cur))
    if stage in STAGES and cur in STAGES:
        ci, ni = STAGES.index(cur), STAGES.index(stage)
        if ni == ci:
            raise TrackError("%s is already at %s" % (fid, cur))
        if ni < ci and not force:
            raise TrackError("going backwards (%s -> %s) needs --force" % (cur, stage))
        if ni > ci + 1 and not force:
            raise TrackError("skipping stages (%s -> %s) needs --force. Next is %s." % (
                cur, stage, STAGES[ci + 1]))
    evidence = (a.get("evidence") or "").strip()
    if not evidence:
        raise TrackError("a stage advances only on evidence: pass --evidence "
                         "(receipt path, test result, filing id)")
    if stage == "dropped" and not (a.get("note") or "").strip():
        raise TrackError("dropping a finding needs --note with the reason")
    if stage == "reported" and not (a.get("to") and a.get("channel")):
        raise TrackError("reported needs --to (recipient) and --channel")
    if stage == "paid":
        try:
            amount = float(a.get("amount"))
        except (TypeError, ValueError):
            raise TrackError("paid needs --amount (use 0 if nothing was paid)")
    _guard(evidence, a.get("note"), a.get("to"), a.get("channel"))

    ts = now()
    notes = row["Notes"]
    if a.get("note"):
        notes = (notes + " ; " if notes else "") + a["note"]
    ctx.check.update(CHECK_COLS, "ID", fid, {"Stage": stage, "Updated": ts,
                                             "Evidence": evidence, "Notes": notes})
    ctx.ledger.append(LEDGER_COLS, {
        "Time (UTC)": ts, "Finding": fid, "Move": "%s -> %s%s" % (cur, stage,
                                                                   " (forced)" if force else ""),
        "Recipient": a.get("to") or "", "Channel": a.get("channel") or "",
        "Evidence": evidence, "Note": a.get("note") or ""})

    if stage == "reported":
        pay = ctx.payouts()
        if not any(r["ID"] == fid for r in pay.rows(PAY_COLS)):
            pay.append(PAY_COLS, {"ID": fid, "Program / vendor": a["to"], "Pays": "unknown",
                                  "Expected": a.get("expected") or "", "Received": "",
                                  "Currency": a.get("currency") or "USD",
                                  "Status": "awaiting", "Updated": ts})
    if stage == "paid":
        pay = ctx.payouts()
        changes = {"Received": ("%g" % amount), "Pays": "yes" if amount > 0 else "no",
                   "Status": "paid" if amount > 0 else "closed, no payout", "Updated": ts}
        if a.get("currency"):
            changes["Currency"] = a["currency"]
        if not pay.update(PAY_COLS, "ID", fid, changes):
            changes.update({"ID": fid, "Program / vendor": a.get("to") or "",
                            "Expected": a.get("expected") or "",
                            "Currency": a.get("currency") or "USD"})
            pay.append(PAY_COLS, changes)
    print("%s: %s -> %s" % (fid, cur, stage))


def cmd_list(ctx, a):
    rows = ctx.check.rows(CHECK_COLS)
    if a.get("stage"):
        rows = [r for r in rows if r["Stage"] == a["stage"]]
    for r in rows:
        print("%-8s %-10s %-10s %-8s %s | %s" % (r["ID"], r["Stage"], r["Mode"], r["Severity"],
                                                 r["Target"], r["Title"]))
    counts = {}
    for r in ctx.check.rows(CHECK_COLS):
        counts[r["Stage"]] = counts.get(r["Stage"], 0) + 1
    print("total=%d %s" % (sum(counts.values()),
                           " ".join("%s=%d" % (k, counts[k]) for k in STAGES + TERMINAL
                                    if k in counts)))


def cmd_show(ctx, pos):
    if not pos:
        raise TrackError("show needs a finding id")
    r = ctx.finding(pos[0])
    for c in CHECK_COLS:
        print("%-9s %s" % (c + ":", r[c]))
    print("history:")
    for e in ctx.ledger.rows(LEDGER_COLS):
        if e["Finding"] == pos[0]:
            print("  %s  %s  %s %s" % (e["Time (UTC)"], e["Move"],
                                       ("to=" + e["Recipient"]) if e["Recipient"] else "",
                                       ("via=" + e["Channel"]) if e["Channel"] else ""))


def cmd_check(ctx):
    problems = []
    rows = ctx.check.rows(CHECK_COLS)
    ids = [r["ID"] for r in rows]
    for i in set(ids):
        if ids.count(i) > 1:
            problems.append("duplicate id %s in findings-checklist.md" % i)
    events = ctx.ledger.rows(LEDGER_COLS)
    try:
        pay = ctx.payouts().rows(PAY_COLS)
    except TrackError as exc:
        pay = []
        problems.append(str(exc))
    for r in rows:
        fid, st = r["ID"], r["Stage"]
        if st not in STAGES + TERMINAL:
            problems.append("%s has unknown stage %r" % (fid, st))
            continue
        mine = [e for e in events if e["Finding"] == fid]
        if not mine:
            problems.append("%s has no events in progress-ledger.md" % fid)
        if mine and not mine[-1]["Move"].split("->")[-1].strip().split(" ")[0] == st:
            problems.append("%s: checklist says %s but the last ledger move is %r" % (
                fid, st, mine[-1]["Move"]))
        if st in ("reported", "paid"):
            if not any(e["Move"].split("->")[-1].strip().startswith("reported")
                       and e["Recipient"] for e in mine):
                problems.append("%s is %s but the ledger has no reported event with a "
                                "recipient" % (fid, st))
            if not any(p["ID"] == fid for p in pay):
                problems.append("%s is %s but has no row in payouts.md" % (fid, st))
        if st == "paid":
            p = [p for p in pay if p["ID"] == fid]
            if p and not p[0]["Received"]:
                problems.append("%s is paid but payouts.md has no Received amount" % fid)
        if not r["Evidence"] and st != "lead":
            problems.append("%s is %s with no evidence recorded" % (fid, st))
    for p in pay:
        if p["ID"] not in ids:
            problems.append("payouts.md row for unknown finding %s" % p["ID"])
    for e in events:
        if e["Finding"] not in ids:
            problems.append("ledger event for unknown finding %s" % e["Finding"])
    for p in problems:
        print("problem: %s" % p)
    print("%d finding(s), %d problem(s)" % (len(rows), len(problems)))
    return 1 if problems else 0


def cmd_session(tdir, a):
    path = os.path.join(tdir, "session-state.md")
    doc = Doc(path)
    _guard(a.get("last"), a.get("next"))
    for opt, head in (("last", "## Last run"), ("next", "## Next pickup")):
        if not a.get(opt):
            continue
        try:
            i = doc.lines.index(head)
        except ValueError:
            doc.lines += ["", head]
            i = len(doc.lines) - 1
        j = i + 1
        while j < len(doc.lines) and not doc.lines[j].startswith("## "):
            j += 1
        doc.lines[i + 1:j] = ["", "- %s: %s" % (now(), a[opt]), ""]
        doc.dirty = True
    doc.save()
    print("session-state.md updated")


# --------------------------------------------------------------------------- cli
def _parse(argv):
    a, pos = {}, []
    flags = {"force"}
    it = iter(argv)
    for x in it:
        if x.startswith("--"):
            k = x[2:]
            if k in flags:
                a[k] = True
            else:
                try:
                    a[k] = next(it)
                except StopIteration:
                    raise TrackError("--%s needs a value" % k)
        else:
            pos.append(x)
    return a, pos


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 2
    cmd = argv[0]
    try:
        a, pos = _parse(argv[1:])
        tdir = a.get("trackers") or os.environ.get("NULLHAWK_TRACKERS") or "trackers"
        if not os.path.isdir(tdir):
            raise TrackError("tracker dir %s not found. Run from the repo root or set "
                             "NULLHAWK_TRACKERS." % tdir)
        with Locked(tdir):
            if cmd == "session":
                cmd_session(tdir, a)
                return 0
            ctx = Ctx(tdir)
            rc = 0
            if cmd == "add":
                cmd_add(ctx, a)
            elif cmd == "advance":
                cmd_advance(ctx, a, pos)
            elif cmd == "list":
                cmd_list(ctx, a)
            elif cmd == "show":
                cmd_show(ctx, pos)
            elif cmd == "check":
                rc = cmd_check(ctx)
            else:
                print(__doc__)
                return 2
            ctx.save()
            return rc
    except TrackError as exc:
        print("track.py: %s" % exc, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
