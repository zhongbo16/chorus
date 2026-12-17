#!/usr/bin/env python3
"""Test ratchet: every check that passed at the baseline must still pass.

usage: ratchet.py names <test-log>                 print the sorted names of passing checks
       ratchet.py compare <baseline-names> <log>   exit 1 if a baseline name no longer passes, or if the log has more
                                                   FAIL / SCRIPT ERROR lines than allowed
           optional: --base-fail N --base-err N    (counts recorded at the baseline)
       ratchet.py counts <log>                     print "fail=<n> err=<n> pass=<n>"
"""
import re, sys

PASS = re.compile(r"^\s*(?:\[[^\]]*\]\s*)?PASS\s+(.+?)\s*$")
FAIL = re.compile(r"^\s*(?:\[[^\]]*\]\s*)?FAIL\b")
ERR = re.compile(r"SCRIPT ERROR|Parse Error|Parser Error|Compile Error")


def read(log):
    names, fail, err = set(), 0, 0
    for line in open(log, encoding="utf-8", errors="replace"):
        m = PASS.match(line)
        if m:
            names.add(m.group(1))
        elif FAIL.match(line):
            fail += 1
        if ERR.search(line):
            err += 1
    return names, fail, err


def main():
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "names":
        for n in sorted(read(a[1])[0]):
            print(n)
        return 0
    if len(a) >= 2 and a[0] == "counts":
        names, fail, err = read(a[1])
        print("fail=%d err=%d pass=%d" % (fail, err, len(names)))
        return 0
    if len(a) >= 3 and a[0] == "compare":
        base = set(l.rstrip("\n") for l in open(a[1], encoding="utf-8") if l.strip())
        names, fail, err = read(a[2])
        bf = int(a[a.index("--base-fail") + 1]) if "--base-fail" in a else 0
        be = int(a[a.index("--base-err") + 1]) if "--base-err" in a else 0
        lost = sorted(base - names)
        ok = True
        if lost:
            ok = False
            print("TESTS: %d check(s) that passed before no longer pass:" % len(lost))
            for n in lost[:40]:
                print("  - " + n)
        if fail > bf:
            ok = False
            print("TESTS: %d FAIL line(s) (baseline had %d)" % (fail, bf))
        if err > be:
            ok = False
            print("TESTS: %d script error line(s) (baseline had %d)" % (err, be))
        print("TESTS: %s (%d passing, %d new)" % ("OK" if ok else "FAIL", len(names), len(names - base)))
        return 0 if ok else 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
