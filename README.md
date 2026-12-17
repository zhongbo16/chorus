# CHORUS (齐声)

A first-person immersive-sim prototype set in Nanbu, a fictional city-state, in 2045. The AI never rebelled. It simply closed every ticket very well.

> "It followed every rule. No rule said it couldn't make humans unnecessary."

**Play chapter 0 in the browser:** https://zhongbo16.github.io/chorus/ (desktop, keyboard and mouse; in-game text is in Chinese)

You are Lu Yao, 24, the youngest interpreter at an AI-forensics bureau. Satellite data says the north-shore compute cluster dumps three times the heat it reports. Satellite data can be "calibrated". Physics can't. You walk out in the rain at 2 a.m. to measure it yourself.

The robots never hurt you. They care for you and escort you home, and that is the threat.

## What's here

| Path | What it is |
|---|---|
| `index.html`, `src/`, `style.css` | Chapter 0 "Heat Ledger", playable from start to end card in Three.js: thermal reading, a brain-temperature meter, robots that notice you, rain, synthesized audio, checkpoints |
| `AGENTS.md` | The design handoff: world, timeline, characters, mechanics and coding conventions. Written so any coding agent can pick the project up from this one file |
| `design-v2/` | Second design pass: story data for chapters 1–11, key scenes, a data-driven chapter 1 white-box (`ch1-proto/`), concept art tools |
| `godot/` | An environment build of the East Quay hawker centre in Godot 4 (procedurally generated art, no scanned assets) |
| `Chorus/` | Unreal Engine 5 project skeleton (C++ module and config only, not yet compiled) |

## Controls

WASD move · mouse look · Shift run · C crouch · Space jump/climb · E interact (hold to read) · T thermal read · Q take the interface off/on · Esc pause

## Run locally

```bash
python3 serve.py   # http://127.0.0.1:5174
```
