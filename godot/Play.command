#!/bin/bash
set -eu
cd "$(dirname "$0")"
for app in "$HOME/Downloads/Godot.app" "/Applications/Godot.app" "$HOME/Applications/Godot.app"; do
  exe="$app/Contents/MacOS/Godot"
  if [[ -x "$exe" ]]; then
    if [[ ! -f .godot/uid_cache.bin ]] || [[ art/east_quay.glb -nt .godot/uid_cache.bin ]]; then
      "$exe" --headless --path "$PWD" --import
    fi
    exec "$exe" --path "$PWD" -- "$@"
  fi
done
echo '请把 Godot.app 标准版放在下载或应用程序文件夹。'
exit 1
