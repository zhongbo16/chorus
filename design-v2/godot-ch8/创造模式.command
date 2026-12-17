#!/bin/bash
# 双击打开第8章的创造模式：随便走走看看，不计时、没有失败。需要 Godot 4.8 标准版（不是 .NET 版），放在「下载」或「应用程序」文件夹。
set -eu
cd "$(dirname "$0")"
for app in "$HOME/Downloads/Godot.app" "/Applications/Godot.app" "$HOME/Applications/Godot.app"; do
  exe="$app/Contents/MacOS/Godot"
  if [[ -x "$exe" ]]; then
    if [[ ! -d .godot ]] || [[ project.godot -nt .godot ]]; then
      "$exe" --headless --path "$PWD" --import || true
      touch .godot
    fi
    exec "$exe" --path "$PWD" -- --free "$@"
  fi
done
echo '请把 Godot.app 标准版放在下载或应用程序文件夹。'
exit 1
