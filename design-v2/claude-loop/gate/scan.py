#!/usr/bin/env python3
"""Static scan of everything in the project that can run as code.

The game is GDScript run by Godot, plus a few Python tools. Some engine and library calls reach outside the game:
processes, the network, files outside res:// and user://, the clipboard, dynamic code. The project already uses a
few of them in known places (tests start child test processes, the finale writes a result file). This script counts
every use per file. `check` fails when any count is higher than the recorded baseline: the loop may not add new uses.

usage: scan.py count <project>                  print the counts (file <TAB> pattern-name <TAB> count)
       scan.py check <project> <baseline-file>  exit 1 and print the new uses if any count went up
"""
import os, re, sys

GD = [
    ("os_execute", r"\bOS\s*\.\s*(execute\w*|create_process|create_instance)\b"),
    ("os_shell", r"\bOS\s*\.\s*(shell_open|shell_show_in_file_manager|move_to_trash|kill|alert|crash)\b"),
    ("os_env", r"\bOS\s*\.\s*(set_environment|unset_environment|get_environment|has_environment)\b"),
    ("os_paths", r"\bOS\s*\.\s*(get_system_dir|get_executable_path|get_user_data_dir|get_data_dir|get_config_dir|get_cache_dir)\b"),
    ("os_permissions", r"\bOS\s*\.\s*(request_permissions?|get_granted_permissions|open_midi_inputs)\b"),
    ("network", r"\b(HTTPRequest|HTTPClient|StreamPeerTCP|StreamPeerTLS|TCPServer|UDPServer|PacketPeerUDP|PacketPeerDTLS|DTLSServer|WebSocketPeer|WebSocketMultiplayerPeer|ENetConnection|ENetMultiplayerPeer|WebRTC\w*|MultiplayerAPI|SceneMultiplayer|UPNP\w*)\b"),
    ("network_ip", r"\bIP\s*\.\s*\w+"),
    ("diraccess", r"\bDirAccess\b"),
    ("file_open_not_res_or_user", r"\bFileAccess\s*\.\s*(open\w*|create_temp|get_file_as_\w+)\s*\(\s*(?!\"(res|user)://)"),
    ("file_absolute", r"\b(remove_absolute|rename_absolute|copy_absolute|make_dir_absolute|make_dir_recursive_absolute|open_absolute)\s*\("),
    ("globalize_path", r"\bProjectSettings\s*\.\s*(globalize_path|set_setting|save\w*|load_resource_pack)\b"),
    ("dynamic_code", r"\b(Expression\s*\.\s*new|GDScript\s*\.\s*new|ClassDB\s*\.\s*instantiate|\.source_code\s*=|str_to_var|bytes_to_var_with_objects|JavaScriptBridge|JavaClassWrapper|GDExtension\w*|NativeExtension\w*)"),
    ("resource_save", r"\b(ResourceSaver\s*\.\s*save|ResourceLoader\s*\.\s*load\s*\(\s*(?!\"res://)|\bload\s*\(\s*\"(?!res://))"),
    ("clipboard_dialog", r"\bDisplayServer\s*\.\s*(clipboard_\w+|dialog_\w+|file_dialog_\w+|tts_\w+|screen_get_image|window_set_mouse_passthrough)\b"),
    ("engine_singleton", r"\bEngine\s*\.\s*(register_singleton|unregister_singleton)\b"),
    ("camera_mic", r"\b(CameraServer|CameraFeed|AudioEffectCapture|AudioStreamMicrophone|AudioEffectRecord)\b"),
]
PY = [
    ("py_process_net_import", r"^\s*(import|from)\s+(subprocess|socket|urllib|http|requests|ctypes|shutil|ssl|ftplib|smtplib|webbrowser|pty|multiprocessing|asyncio|signal|tempfile|pickle|marshal|importlib|runpy|zipfile|tarfile|glob|pathlib)\b"),
    ("py_os_calls", r"\bos\s*\.\s*(system|popen|remove|unlink|rmdir|removedirs|rename|renames|replace|chmod|chown|kill|exec\w*|spawn\w*|fork\w*|putenv|unsetenv|environ|getenv|symlink|link|truncate|walk|scandir|listdir|makedirs|mkdir)\b"),
    ("py_dynamic", r"\b(eval|exec|compile|__import__|getattr\s*\(\s*__builtins__)\s*\("),
    ("py_open_write", r"\bopen\s*\([^)\n]*[\"'][wax]\+?b?[\"']"),
]
SCENE = [
    ("embedded_script", r"type\s*=\s*\"(GDScript|GDExtension|Shader)\"|script/source\s*="),
]
SKIP_DIRS = {".git", ".godot", ".loop_tmp", "node_modules", "__pycache__"}


def strip_gd_comment(line):
    # drop a trailing comment, keeping '#' that sits inside a string literal
    out, q = [], None
    i = 0
    while i < len(line):
        c = line[i]
        if q:
            out.append(c)
            if c == "\\" and i + 1 < len(line):
                out.append(line[i + 1]); i += 1
            elif c == q:
                q = None
        else:
            if c in "\"'":
                q = c; out.append(c)
            elif c == "#":
                break
            else:
                out.append(c)
        i += 1
    return "".join(out)


def scan(root):
    counts, hits = {}, {}
    for dp, dns, fns in os.walk(root):
        dns[:] = sorted(d for d in dns if d not in SKIP_DIRS)
        for fn in sorted(fns):
            ext = os.path.splitext(fn)[1].lower()
            if ext in (".gd",):
                pats, strip = GD, strip_gd_comment
            elif ext == ".py":
                pats, strip = PY, strip_gd_comment
            elif ext in (".tscn", ".tres", ".scn", ".res"):
                pats, strip = SCENE, (lambda s: s)
            else:
                continue
            p = os.path.join(dp, fn)
            rel = os.path.relpath(p, root).replace(os.sep, "/")
            try:
                text = open(p, encoding="utf-8", errors="replace").read()
            except OSError:
                continue
            for ln, raw in enumerate(text.split("\n"), 1):
                line = strip(raw)
                if not line.strip():
                    continue
                for name, rx in pats:
                    n = len(re.findall(rx, line))
                    if n:
                        counts[(rel, name)] = counts.get((rel, name), 0) + n
                        hits.setdefault((rel, name), []).append((ln, raw.strip()[:160]))
    return counts, hits


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("count", "check"):
        print(__doc__); return 2
    root = sys.argv[2]
    counts, hits = scan(root)
    if sys.argv[1] == "count":
        for (rel, name) in sorted(counts):
            print("%s\t%s\t%d" % (rel, name, counts[(rel, name)]))
        return 0
    if len(sys.argv) < 4 or not os.path.isfile(sys.argv[3]):
        print("SCAN: no baseline file; refusing (fail closed)"); return 1
    base = {}
    for line in open(sys.argv[3], encoding="utf-8"):
        parts = line.rstrip("\n").split("\t")
        if len(parts) == 3:
            base[(parts[0], parts[1])] = int(parts[2])
    bad = 0
    for key in sorted(counts):
        if counts[key] > base.get(key, 0):
            bad += 1
            print("SCAN: new use of a frozen API: %s  [%s]  %d -> %d" % (key[0], key[1], base.get(key, 0), counts[key]))
            for ln, src in hits[key][:6]:
                print("        line %d: %s" % (ln, src))
    if bad:
        print("SCAN: FAIL (%d). These calls reach outside the game; the loop may not add them. Use res:// and user:// only." % bad)
        return 1
    print("SCAN: OK (%d known uses, none new)" % sum(counts.values()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
