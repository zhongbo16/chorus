# Shared shell functions for the CHORUS improvement loop.
# Written for macOS's bash 3.2 and BSD tools (no `timeout`, no associative arrays, no GNU-only flags). Also runs on Linux.

say()  { printf '%s\n' "$*"; }
warn() { printf '!! %s\n' "$*" >&2; }
die()  { printf '\n停下了：%s\n' "$*" >&2; exit 1; }

# GUARD must be set by the caller (the claude-loop folder). Everything else is derived from it.
loop_paths() {
  PROJ="$(cd "$GUARD/../godot-ch8" 2>/dev/null && pwd -P)" || die "找不到游戏工程文件夹（应在 $GUARD/../godot-ch8）。"
  GUARD="$(cd "$GUARD" && pwd -P)"
  STATE="$GUARD/state"; LOGS="$GUARD/logs"
  mkdir -p "$STATE" "$LOGS"
  GD="$GUARD/bin/gd"
}

# Run a command with a wall-clock limit (seconds). Exit status 142 means it was cut off.
run_to() {
  local secs="$1"; shift
  if ! command -v perl >/dev/null 2>&1; then "$@"; return $?; fi
  perl -e 'my $s = shift @ARGV; alarm $s; exec @ARGV or die "exec failed: $!\n";' "$secs" "$@"
}

# A real python3 (on a Mac without the developer tools, /usr/bin/python3 is a stub that pops up an install dialog).
find_python() {
  local c
  if [ -n "${LOOP_PYTHON:-}" ] && [ -x "$LOOP_PYTHON" ]; then PY="$LOOP_PYTHON"; return 0; fi
  for c in /opt/homebrew/bin/python3 /usr/local/bin/python3 /Library/Frameworks/Python.framework/Versions/Current/bin/python3; do
    if [ -x "$c" ]; then PY="$c"; return 0; fi
  done
  if [ "$(uname -s)" = "Darwin" ]; then
    if xcode-select -p >/dev/null 2>&1 && [ -x /usr/bin/python3 ]; then PY=/usr/bin/python3; return 0; fi
    return 1
  fi
  c="$(command -v python3 2>/dev/null)" && [ -n "$c" ] && { PY="$c"; return 0; }
  return 1
}

find_git() {
  local c
  for c in /opt/homebrew/bin/git /usr/local/bin/git; do
    if [ -x "$c" ]; then GIT="$c"; return 0; fi
  done
  if [ "$(uname -s)" = "Darwin" ]; then
    if xcode-select -p >/dev/null 2>&1 && [ -x /usr/bin/git ]; then GIT=/usr/bin/git; return 0; fi
    return 1
  fi
  c="$(command -v git 2>/dev/null)" && [ -n "$c" ] && { GIT="$c"; return 0; }
  return 1
}

# Godot 4.8 standard build. GODOT_IN_HOME=1 when the only copy lives under the home folder.
find_godot() {
  local c
  GODOT_IN_HOME=0
  if [ -n "${LOOP_GODOT:-}" ] && [ -x "$LOOP_GODOT" ]; then GODOT="$LOOP_GODOT"; return 0; fi
  for c in "/Applications/Godot.app/Contents/MacOS/Godot" "$HOME/Applications/Godot.app/Contents/MacOS/Godot" "$HOME/Downloads/Godot.app/Contents/MacOS/Godot" /home/claude/godot/Godot_v4.8-stable_linux.x86_64; do
    if [ -x "$c" ]; then
      GODOT="$c"
      case "$c" in "$HOME"/*) GODOT_IN_HOME=1 ;; esac
      return 0
    fi
  done
  return 1
}

find_claude() {
  local c
  if [ -n "${LOOP_CLAUDE:-}" ] && [ -x "$LOOP_CLAUDE" ]; then CLAUDE="$LOOP_CLAUDE"; return 0; fi
  c="$(command -v claude 2>/dev/null)" && [ -n "$c" ] && { CLAUDE="$c"; return 0; }
  for c in "$HOME/.local/bin/claude" "$HOME/.claude/local/claude" /opt/homebrew/bin/claude /usr/local/bin/claude "$HOME/.npm-global/bin/claude"; do
    if [ -x "$c" ]; then CLAUDE="$c"; return 0; fi
  done
  return 1
}

# The project must be its own git repository. Never let a git command fall through to a repository above it.
assert_repo() {
  local top
  [ -d "$PROJ/.git" ] || die "游戏工程还不是独立的 git 仓库（$PROJ/.git 不存在）。"
  top="$("$GIT" -C "$PROJ" rev-parse --show-toplevel 2>/dev/null)" || die "git 读不到 $PROJ。"
  top="$(cd "$top" && pwd -P)"
  [ "$top" = "$PROJ" ] || die "git 的仓库根是 $top，不是 $PROJ。为了不碰到你原来的仓库，这里不继续。"
}

pgit() { "$GIT" -C "$PROJ" -c user.name="chorus-loop" -c user.email="loop@localhost" -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }

# Read KEY=VALUE from loop.conf (no shell evaluation of the file).
conf() {
  local key="$1" def="${2:-}" v
  v="$(grep -E "^${key}=" "$GUARD/loop.conf" 2>/dev/null | tail -n 1 | cut -d= -f2- | sed -e 's/[[:space:]]*#.*$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  if [ -n "$v" ]; then printf '%s' "$v"; else printf '%s' "$def"; fi
}

# A private user-data folder for one Godot run, so tests never touch the player's real save files.
fresh_xdg() {
  local base="$1" d
  mkdir -p "$base"
  d="$(mktemp -d "$base/xdg.XXXXXX")" || return 1
  mkdir -p "$d/data" "$d/config" "$d/cache"
  printf '%s' "$d"
}
