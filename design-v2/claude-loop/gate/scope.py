#!/usr/bin/env python3
"""Scope check: what did this cycle change, and was it allowed to?

Reads the working tree's changes from git (the project is its own repository) and rejects the cycle when any changed
path is protected, has a file type that is not on the allowed list, is a symbolic link, is too big, or when an
existing test file lost assertions. This runs in the launcher, outside Claude Code: it does not depend on Claude Code
having enforced anything.

usage: scope.py <project> <git-binary> <guard-dir> [--max-files N] [--max-file-mb N] [--max-total-mb N]
prints one line per changed path, then SCOPE: OK or SCOPE: FAIL; exit 0 / 1
"""
import fnmatch, os, re, subprocess, sys


def read_list(path):
    out = []
    for line in open(path, encoding="utf-8"):
        line = line.split("#", 1)[0].strip()
        if line:
            out.append(line)
    return out


def match_any(rel, pats):
    for p in pats:
        if fnmatch.fnmatchcase(rel, p):
            return p
        if p.endswith("/**") and (rel == p[:-3] or rel.startswith(p[:-2])):
            return p
        if "/" not in p and fnmatch.fnmatchcase(os.path.basename(rel), p):
            return p
    return None


def git(gitbin, proj, *args):
    return subprocess.run([gitbin, "-C", proj, "-c", "core.quotepath=false"] + list(args), stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def changes(gitbin, proj):
    r = git(gitbin, proj, "status", "--porcelain=v1", "-z", "--untracked-files=all")
    if r.returncode != 0:
        raise SystemExit("SCOPE: FAIL (git status failed: %s)" % r.stderr.decode("utf-8", "replace").strip())
    parts = r.stdout.decode("utf-8", "surrogateescape").split("\0")
    out, i = [], 0
    while i < len(parts):
        e = parts[i]; i += 1
        if len(e) < 4:
            continue
        code, path = e[:2], e[3:]
        if code[0] in "RC" or code[1] in "RC":
            old = parts[i] if i < len(parts) else ""; i += 1
            out.append(("D", old)); out.append(("A", path))
        elif "D" in code:
            out.append(("D", path))
        elif code == "??" or "A" in code:
            out.append(("A", path))
        else:
            out.append(("M", path))
    return out


def count_checks(text):
    n = 0
    for line in text.split("\n"):
        code = line.split("#", 1)[0]          # a commented-out assertion does not count
        n += len(re.findall(r"\bcheck\s*\(", code))
    return n


def main():
    if len(sys.argv) < 4:
        print(__doc__); return 2
    proj, gitbin, guard = sys.argv[1], sys.argv[2], sys.argv[3]
    opt = {"--max-files": 400, "--max-file-mb": 8, "--max-total-mb": 80}
    a = sys.argv[4:]
    for k in list(opt):
        if k in a:
            opt[k] = float(a[a.index(k) + 1])
    protected = read_list(os.path.join(guard, "gate", "protected.txt"))
    allowed_ext = set(x.lower() for x in read_list(os.path.join(guard, "gate", "allowed_ext.txt")))
    ch = changes(gitbin, proj)
    bad, total = [], 0
    for kind, rel in ch:
        why = None
        full = os.path.join(proj, rel)
        if rel.startswith("/") or ".." in rel.split("/"):
            why = "path leaves the project"
        hit = match_any(rel, protected)
        if not why and hit:
            why = "protected (%s)" % hit
        if not why and kind != "D":
            ext = os.path.splitext(rel)[1].lower()
            if os.path.islink(full):
                why = "symbolic link"
            elif ext not in allowed_ext:
                why = "file type %s is not allowed" % (ext or "(none)")
            elif os.path.isfile(full):
                sz = os.path.getsize(full)
                total += sz
                if sz > opt["--max-file-mb"] * 1024 * 1024:
                    why = "file is %.1f MB (limit %.0f)" % (sz / 1048576.0, opt["--max-file-mb"])
                elif os.access(full, os.X_OK) and ext not in (".py",):
                    why = "file is marked executable"
        if not why and kind == "M" and rel.startswith("tests/") and rel.endswith(".gd"):
            old = git(gitbin, proj, "show", "HEAD:" + rel)
            if old.returncode == 0:
                was = count_checks(old.stdout.decode("utf-8", "replace"))
                now = count_checks(open(full, encoding="utf-8", errors="replace").read())
                if now < was:
                    why = "test lost assertions (check( %d -> %d)" % (was, now)
        print("  %s %s%s" % (kind, rel, ("   <-- " + why) if why else ""))
        if why:
            bad.append((rel, why))
    if len(ch) > opt["--max-files"]:
        bad.append(("*", "%d files changed (limit %d)" % (len(ch), opt["--max-files"])))
    if total > opt["--max-total-mb"] * 1024 * 1024:
        bad.append(("*", "%.1f MB added or changed (limit %.0f)" % (total / 1048576.0, opt["--max-total-mb"])))
    if bad:
        print("SCOPE: FAIL")
        for rel, why in bad:
            print("  - %s: %s" % (rel, why))
        return 1
    print("SCOPE: OK (%d paths changed)" % len(ch))
    return 0


if __name__ == "__main__":
    sys.exit(main())
