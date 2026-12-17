#!/usr/bin/env python3
"""Fill settings.template.json and write the settings file for this machine.

usage: mksettings.py <guard-dir> <project-dir> <block-reads: true|false> <outside-sandbox: 0|1|2> <out-file>
"""
import json, os, sys


def main():
    guard, proj, block, shots_out, out = sys.argv[1:6]
    gd = os.path.join(guard, "bin", "gd")
    raw = open(os.path.join(guard, "settings.template.json"), encoding="utf-8").read()
    raw = raw.replace("//@@PROJ@@", "/" + proj).replace("//@@GUARD@@", "/" + guard).replace("@@GD@@", gd)
    raw = raw.replace("@@PROJ_ABS@@", proj).replace("@@GUARD_ABS@@", guard)
    s = json.loads(raw)
    s.pop("_doc", None)
    s["permissions"]["blockReadsOutsideWorkingDirectories"] = (block == "true")
    # shots_out: 0 = everything sandboxed; 1 = only `gd shots` and `gd perf` outside; 2 = every gd sub-command outside
    s["sandbox"]["excludedCommands"] = {"1": [gd + " shots *", gd + " perf *"], "2": [gd + " *", gd]}.get(shots_out, [])
    deny = s["permissions"]["deny"]
    for line in open(os.path.join(guard, "gate", "protected.txt"), encoding="utf-8"):
        p = line.split("#", 1)[0].strip()
        if not p:
            continue
        if "/" not in p:
            rule = "Edit(/%s/**/%s)" % (proj, p)       # a bare name or *.ext: at any depth
            deny.append("Edit(/%s/%s)" % (proj, p))
        else:
            rule = "Edit(/%s/%s)" % (proj, p)
        if rule not in deny:
            deny.append(rule)
    for r in s["permissions"]["allow"] + deny:
        if "@@" in r:
            raise SystemExit("unfilled placeholder in rule: " + r)
    json.dump(s, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("settings: %d allow rules, %d deny rules, reads outside the project %s, shots %s" % (
        len(s["permissions"]["allow"]), len(deny), "blocked" if block == "true" else "not blocked",
        {"1": "outside the sandbox", "2": "and all gd commands outside the sandbox"}.get(shots_out, "inside the sandbox")))


if __name__ == "__main__":
    main()
