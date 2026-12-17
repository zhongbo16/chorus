#!/bin/bash
# Screenshot tour (software Vulkan under xvfb). Usage: tools/shots.sh [--only=name,name]
cd "$(dirname "$0")/.."
G=${G:-$(command -v godot || echo /home/claude/godot/Godot_v4.8-stable_linux.x86_64)}
timeout ${T:-900} xvfb-run -a -s "-screen 0 1280x720x24" $G --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --resolution 640x360 -- --shots=$PWD/shots "$@" > /tmp/ch8_shots.log 2>&1
echo "EXIT $?" >> /tmp/ch8_shots.log
