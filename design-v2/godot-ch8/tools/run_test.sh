#!/bin/bash
# Runs the headless test with a hard timeout; log in /tmp/ch8_test.log
cd "$(dirname "$0")/.."
G=${G:-$(command -v godot || echo /home/claude/godot/Godot_v4.8-stable_linux.x86_64)}
timeout ${T:-900} $G --headless --path . --fixed-fps 60 -- --test > /tmp/ch8_test.log 2>&1
code=$?
echo "EXIT $code" >> /tmp/ch8_test.log
exit $code
