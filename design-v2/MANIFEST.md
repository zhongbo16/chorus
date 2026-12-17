# design-v2 清单与校验

生成时间：2026-12-15 13:57（云端工作区的时钟）。由 `make_manifest.py` 生成，检查都是实际跑出来的。

## 摘要

本目录（不含本文件）共有 264 个文件，总大小 45,117,413 字节。全部检查的结果与交付时一致。第二个小样的前两版各有一项设计目标没达成，留作记录；第三版全部通过。见下表和 `reef/README.md`。

## 检查

| 检查 | 结果 | 说明 |
|---|---|---|
| JSON 全部可解析 | 通过 | 22 个文件 |
| 文本文件均为合法 UTF-8 | 通过 | 无例外 |
| HTML 里没有外部地址和联网调用 | 通过 | 无匹配 |
| story/check_numbers.py | 通过 | 退出码 0；最后一行：共 FAIL: 0 |
| review/numbers.py | 通过 | 退出码 0；最后一行：   skin contact limit ~43-44C; doc 03 pocket 52C |
| tickets/sim.test.mjs | 通过 | 退出码 0；最后一行：23 passed. |
| layout/validate_layout.py | 通过 | 退出码 0；最后一行：32/32 checks passed |
| layout/validate_ch1.py | 通过 | 退出码 0；最后一行：19/19 checks passed |
| npc/validate_npc.py | 通过 | 退出码 0；最后一行：OK |
| npc/voice_lint.py（0 个错误才算过；复核项不算） | 通过 | 退出码 0；最后一行：RESULT: 0 errors, 26 review items |
| ch1-proto/test/playthrough.py（没有在这里重跑：它要开浏览器走完一章，约十分钟；记的是交付时的结果） | 通过 | 最后一行：27 passed, 0 failed |
| godot-ch8/tools/validate_ch8.py | 通过 | 退出码 0；最后一行：VALIDATE CH8: OK |
| godot-ch8 无头测试（没有在这里重跑：要开 Godot 走四种完整通关和创造模式，约十分钟；记的是交付前在干净副本里跑的结果） | 通过 | 86 项 PASS，0 项 FAIL；最后一项：PASS CH8 STAGE 5 |
| reef/sim.test.mjs（第三版） | 通过 | 退出码 0；最后一行：24 passed, 0 failed |
| reef/v2/sim.test.mjs（结果与交付时一致） | 通过 | 最后一行：17 passed, 1 failed。不通过的一项是设计目标「看浪有用」，第三版解决了它 |
| reef/v1/sim.test.mjs（结果与交付时一致） | 通过 | 最后一行：18 passed, 1 failed。不通过的一项是设计目标「假装随机的人会被猜中」，第一版因此被放弃 |

## 文件清单

| 相对路径 | 大小（字节） | 行数 |
|---|---:|---:|
| AGENTS_v2_addendum.md | 34,828 | 327 |
| BIBLE_v2.md | 136,175 | 1,505 |
| KEY_SCENES.md | 8,552 | 226 |
| NIGHT_PLAN.md | 9,790 | 90 |
| README.md | 6,134 | 49 |
| art/README.md | 8,558 | 72 |
| art/index.html | 196,641 | 3,090 |
| art/shots/colorscript.png | 320,431 | 二进制 |
| art/shots/lineup.png | 4,934,399 | 二进制 |
| art/shots/robots.png | 2,266,426 | 二进制 |
| art/shots/sheet_thermal.png | 3,313,493 | 二进制 |
| art/shots/sheet_visible.png | 4,454,468 | 二进制 |
| art/src/actors.js | 21,043 | 二进制 |
| art/src/app.js | 7,072 | 二进制 |
| art/src/draw.js | 18,832 | 二进制 |
| art/src/extras.js | 26,054 | 二进制 |
| art/src/lib.js | 14,742 | 二进制 |
| art/src/page.html | 9,722 | 136 |
| art/src/scene01.js | 14,769 | 二进制 |
| art/src/scene02.js | 7,793 | 二进制 |
| art/src/scene03.js | 7,141 | 二进制 |
| art/src/scene04.js | 16,668 | 二进制 |
| art/src/scene05.js | 21,598 | 二进制 |
| art/src/scene06.js | 6,904 | 二进制 |
| art/src/scene08.js | 9,045 | 二进制 |
| art/src/scene09.js | 10,237 | 二进制 |
| art/src/scene10.js | 5,182 | 二进制 |
| art/tools/build.py | 549 | 8 |
| art/tools/page.py | 2,838 | 38 |
| art/tools/sheet.py | 1,309 | 16 |
| art/tools/shoot.py | 1,594 | 21 |
| ch1-proto/DATA_ISSUES.md | 9,969 | 64 |
| ch1-proto/README.md | 15,359 | 150 |
| ch1-proto/ch1.css | 1,771 | 二进制 |
| ch1-proto/data/ch1.json | 10,557 | 454 |
| ch1-proto/data/nanbu_ch1_draft.json | 676,147 | 0 |
| ch1-proto/index.html | 2,416 | 60 |
| ch1-proto/shots/01_lobby.png | 208,140 | 二进制 |
| ch1-proto/shots/02_corridor_visible.png | 350,997 | 二进制 |
| ch1-proto/shots/03_corridor_thermal_0210.png | 127,823 | 二进制 |
| ch1-proto/shots/04_clamp_reading.png | 306,311 | 二进制 |
| ch1-proto/shots/05_fail_escort.png | 116,653 | 二进制 |
| ch1-proto/shots/06_ending_lu_heng.png | 386,474 | 二进制 |
| ch1-proto/shots/07_endcard.png | 230,838 | 二进制 |
| ch1-proto/src/audio.js | 4,998 | 二进制 |
| ch1-proto/src/defaults.js | 2,122 | 二进制 |
| ch1-proto/src/hud.js | 4,280 | 二进制 |
| ch1-proto/src/input.js | 1,195 | 二进制 |
| ch1-proto/src/layout.js | 16,830 | 二进制 |
| ch1-proto/src/main.js | 13,859 | 二进制 |
| ch1-proto/src/physics.js | 1,978 | 二进制 |
| ch1-proto/src/player.js | 6,569 | 二进制 |
| ch1-proto/src/robots.js | 15,519 | 二进制 |
| ch1-proto/src/script.js | 14,557 | 二进制 |
| ch1-proto/src/textures.js | 6,061 | 二进制 |
| ch1-proto/src/thermal.js | 2,601 | 二进制 |
| ch1-proto/src/ui_ch1.js | 4,615 | 二进制 |
| ch1-proto/style.css | 7,846 | 二进制 |
| ch1-proto/test/last_run.txt | 3,472 | 二进制 |
| ch1-proto/test/playthrough.py | 21,655 | 369 |
| ch1-proto/tools/patch_data.py | 2,849 | 66 |
| ch1-proto/vendor/three/LICENSE | 1,081 | 二进制 |
| ch1-proto/vendor/three/build/three.module.js | 1,314,681 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/EffectComposer.js | 4,651 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/MaskPass.js | 2,231 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/OutputPass.js | 2,524 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/Pass.js | 1,706 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/RenderPass.js | 1,941 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/ShaderPass.js | 1,576 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/postprocessing/UnrealBloomPass.js | 12,410 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/shaders/CopyShader.js | 571 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/shaders/LuminosityHighPassShader.js | 1,147 | 二进制 |
| ch1-proto/vendor/three/examples/jsm/shaders/OutputShader.js | 1,490 | 二进制 |
| godot-ch8/DATA_ISSUES.md | 6,050 | 37 |
| godot-ch8/DESIGN.md | 14,147 | 127 |
| godot-ch8/MAP.png | 505,926 | 二进制 |
| godot-ch8/Play.command | 602 | 16 |
| godot-ch8/README.md | 12,558 | 155 |
| godot-ch8/chapters/ch8/layout.json | 91,190 | 12,106 |
| godot-ch8/chapters/ch8/story.json | 52,751 | 2,356 |
| godot-ch8/main.tscn | 165 | 6 |
| godot-ch8/project.godot | 706 | 33 |
| godot-ch8/scripts/chapter.gd | 23,580 | 785 |
| godot-ch8/scripts/chapter.gd.uid | 19 | 二进制 |
| godot-ch8/scripts/codex.gd | 4,123 | 152 |
| godot-ch8/scripts/codex.gd.uid | 19 | 二进制 |
| godot-ch8/scripts/dialogue.gd | 8,098 | 279 |
| godot-ch8/scripts/dialogue.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/finale.gd | 9,319 | 283 |
| godot-ch8/scripts/finale.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/hud.gd | 24,272 | 757 |
| godot-ch8/scripts/hud.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/interact.gd | 13,879 | 490 |
| godot-ch8/scripts/interact.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/interlude_score.gd | 6,660 | 192 |
| godot-ch8/scripts/interlude_score.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/jump.gd | 3,754 | 118 |
| godot-ch8/scripts/jump.gd.uid | 19 | 二进制 |
| godot-ch8/scripts/layout.gd | 68,146 | 1,555 |
| godot-ch8/scripts/layout.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/map.gd | 9,913 | 263 |
| godot-ch8/scripts/map.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/player.gd | 5,897 | 184 |
| godot-ch8/scripts/player.gd.uid | 19 | 二进制 |
| godot-ch8/scripts/reef.gd | 17,314 | 564 |
| godot-ch8/scripts/reef.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/reef_core.gd | 21,090 | 701 |
| godot-ch8/scripts/reef_core.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/reef_text.gd | 4,089 | 94 |
| godot-ch8/scripts/reef_text.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/robots.gd | 26,421 | 811 |
| godot-ch8/scripts/robots.gd.uid | 19 | 二进制 |
| godot-ch8/scripts/script_runner.gd | 4,047 | 145 |
| godot-ch8/scripts/script_runner.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/sfx.gd | 9,876 | 343 |
| godot-ch8/scripts/sfx.gd.uid | 19 | 二进制 |
| godot-ch8/scripts/thermal.gd | 6,103 | 200 |
| godot-ch8/scripts/thermal.gd.uid | 20 | 二进制 |
| godot-ch8/scripts/tour.gd | 11,565 | 339 |
| godot-ch8/scripts/tour.gd.uid | 19 | 二进制 |
| godot-ch8/shaders/coral.gdshader | 2,717 | 55 |
| godot-ch8/shaders/coral.gdshader.uid | 19 | 二进制 |
| godot-ch8/shaders/glow.gdshader | 764 | 14 |
| godot-ch8/shaders/glow.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/post.gdshader | 620 | 14 |
| godot-ch8/shaders/post.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/rain.gdshader | 295 | 11 |
| godot-ch8/shaders/rain.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/sea.gdshader | 2,060 | 46 |
| godot-ch8/shaders/sea.gdshader.uid | 19 | 二进制 |
| godot-ch8/shaders/sky.gdshader | 798 | 18 |
| godot-ch8/shaders/sky.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/streak.gdshader | 1,292 | 25 |
| godot-ch8/shaders/streak.gdshader.uid | 19 | 二进制 |
| godot-ch8/shaders/surface.gdshader | 2,696 | 60 |
| godot-ch8/shaders/surface.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/thermal.gdshader | 1,521 | 35 |
| godot-ch8/shaders/thermal.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/thermal_post.gdshader | 445 | 10 |
| godot-ch8/shaders/thermal_post.gdshader.uid | 20 | 二进制 |
| godot-ch8/shaders/thermal_sea.gdshader | 1,737 | 45 |
| godot-ch8/shaders/thermal_sea.gdshader.uid | 20 | 二进制 |
| godot-ch8/shots/.gdignore | 0 | 二进制 |
| godot-ch8/shots/00_title.png | 193,300 | 二进制 |
| godot-ch8/shots/01_spawn_north.png | 265,343 | 二进制 |
| godot-ch8/shots/02_first_fork_signs.png | 282,193 | 二进制 |
| godot-ch8/shots/03_station_frame.png | 306,073 | 二进制 |
| godot-ch8/shots/04_lit_side.png | 316,572 | 二进制 |
| godot-ch8/shots/05_v7_and_crab.png | 294,505 | 二进制 |
| godot-ch8/shots/06_boat.png | 280,311 | 二进制 |
| godot-ch8/shots/07_reef_console.png | 282,240 | 二进制 |
| godot-ch8/shots/08_intercept.png | 294,106 | 二进制 |
| godot-ch8/shots/09_notebook.png | 295,507 | 二进制 |
| godot-ch8/shots/10_thermal_station.png | 327,151 | 二进制 |
| godot-ch8/shots/10b_station_visible.png | 289,823 | 二进制 |
| godot-ch8/shots/11_stack_from_reef.png | 247,630 | 二进制 |
| godot-ch8/shots/12_landing_shore.png | 259,338 | 二进制 |
| godot-ch8/shots/13_tongue_thermal.png | 348,782 | 二进制 |
| godot-ch8/shots/14_gallery.png | 254,065 | 二进制 |
| godot-ch8/shots/15_med_yard_guide.png | 289,098 | 二进制 |
| godot-ch8/shots/16_turbine_hall.png | 298,274 | 二进制 |
| godot-ch8/shots/17_stack_thermal_mid.png | 380,019 | 二进制 |
| godot-ch8/shots/18_stack_thermal_wide.png | 377,740 | 二进制 |
| godot-ch8/shots/19_generator_cabinet.png | 296,538 | 二进制 |
| godot-ch8/shots/20_compute_hall.png | 324,741 | 二进制 |
| godot-ch8/shots/21_cheng_room.png | 276,276 | 二进制 |
| godot-ch8/shots/22_cheng_room_thermal.png | 360,580 | 二进制 |
| godot-ch8/shots/23_rehearsal_hall.png | 239,412 | 二进制 |
| godot-ch8/shots/23b_hall_from_podium.png | 323,797 | 二进制 |
| godot-ch8/shots/24_ledger.png | 330,174 | 二进制 |
| godot-ch8/shots/25_cheng_pre_answer.png | 340,739 | 二进制 |
| godot-ch8/shots/26_console_gate.png | 237,479 | 二进制 |
| godot-ch8/shots/27_copies_amber.png | 338,280 | 二进制 |
| godot-ch8/shots/27b_copies_amber_door.png | 267,135 | 二进制 |
| godot-ch8/shots/28_door_left.png | 263,242 | 二进制 |
| godot-ch8/shots/29_door_right.png | 236,576 | 二进制 |
| godot-ch8/shots/30_door_thermal.png | 350,187 | 二进制 |
| godot-ch8/shots/31_interlude_mid.png | 9,767 | 二进制 |
| godot-ch8/shots/32_interlude_complete.png | 29,760 | 二进制 |
| godot-ch8/shots/33_end_card.png | 159,117 | 二进制 |
| godot-ch8/shots/34_codex.png | 220,129 | 二进制 |
| godot-ch8/shots/35_pause_jump_menu.png | 148,681 | 二进制 |
| godot-ch8/shots/40_th_compute_door.png | 288,732 | 二进制 |
| godot-ch8/shots/40_th_gallery_mouth.png | 268,901 | 二进制 |
| godot-ch8/shots/40_th_hall_door.png | 267,172 | 二进制 |
| godot-ch8/shots/40_th_room_door.png | 337,451 | 二进制 |
| godot-ch8/shots/40_th_turbine_door.png | 271,162 | 二进制 |
| godot-ch8/shots/40_th_yard.png | 259,554 | 二进制 |
| godot-ch8/shots/41_figure_cheng.png | 324,471 | 二进制 |
| godot-ch8/shots/42_figure_guide.png | 286,098 | 二进制 |
| godot-ch8/shots/43_map_free.png | 105,228 | 二进制 |
| godot-ch8/shots/44_map_normal_midcrossing.png | 114,465 | 二进制 |
| godot-ch8/shots/45_flight_reef.png | 253,766 | 二进制 |
| godot-ch8/shots/46_flight_plant.png | 262,962 | 二进制 |
| godot-ch8/shots/47_worklight_reef.png | 293,637 | 二进制 |
| godot-ch8/shots/48_worklight_plant.png | 329,299 | 二进制 |
| godot-ch8/shots/49_worklight_hall.png | 358,302 | 二进制 |
| godot-ch8/tests/last_run.txt | 2,657 | 二进制 |
| godot-ch8/tests/parity.gd | 11,094 | 283 |
| godot-ch8/tests/parity.gd.uid | 20 | 二进制 |
| godot-ch8/tests/test_ch8.gd | 35,341 | 848 |
| godot-ch8/tests/test_ch8.gd.uid | 20 | 二进制 |
| godot-ch8/tests/test_styles.gd | 24,262 | 573 |
| godot-ch8/tests/test_styles.gd.uid | 20 | 二进制 |
| godot-ch8/tests/vectors.json | 7,484,437 | 0 |
| godot-ch8/tools/gen_layout_ch8.py | 47,863 | 743 |
| godot-ch8/tools/make_map.py | 17,768 | 205 |
| godot-ch8/tools/run_test.sh | 342 | 8 |
| godot-ch8/tools/shots.sh | 453 | 6 |
| godot-ch8/tools/story_spec.json | 49,648 | 2,278 |
| godot-ch8/tools/validate_ch8.py | 8,144 | 203 |
| godot-ch8/创造模式.command | 672 | 16 |
| layout/README.md | 22,939 | 198 |
| layout/README_ch1.md | 12,017 | 151 |
| layout/gen_ch1_draft.py | 24,359 | 350 |
| layout/nanbu_ch0.json | 365,563 | 22,192 |
| layout/nanbu_ch0.schema.json | 13,911 | 887 |
| layout/nanbu_ch1_draft.json | 676,014 | 0 |
| layout/tools/build_layout.py | 33,618 | 630 |
| layout/tools/dump.mjs | 2,249 | 25 |
| layout/tools/physics.mjs | 637 | 5 |
| layout/tools/run_extract.sh | 882 | 15 |
| layout/tools/textures.mjs | 678 | 7 |
| layout/tools/three.mjs | 4,056 | 52 |
| layout/validate_ch1.py | 19,023 | 407 |
| layout/validate_layout.py | 30,209 | 506 |
| npc/README.md | 9,304 | 77 |
| npc/characters.json | 92,551 | 3,933 |
| npc/relocate_sources.py | 2,439 | 50 |
| npc/robots.json | 41,055 | 1,675 |
| npc/validate_npc.py | 12,286 | 297 |
| npc/voice_lint.py | 24,898 | 617 |
| reef/README.md | 12,350 | 112 |
| reef/index.html | 68,553 | 1,069 |
| reef/shoot.py | 5,934 | 89 |
| reef/sim.test.mjs | 17,970 | 229 |
| reef/v1/README.md | 13,573 | 122 |
| reef/v1/index.html | 50,938 | 890 |
| reef/v1/sim.test.mjs | 17,154 | 291 |
| reef/v2/README.md | 12,735 | 128 |
| reef/v2/index.html | 59,338 | 975 |
| reef/v2/sim.test.mjs | 15,370 | 231 |
| review/APPLIED.md | 1,881 | 22 |
| review/APPLIED_KEY_SCENES.md | 3,599 | 33 |
| review/DRIFT_REPORT.md | 4,529 | 69 |
| review/REVIEW.md | 24,245 | 121 |
| review/REVIEW_KEY_SCENES.md | 24,845 | 196 |
| review/numbers.py | 4,113 | 70 |
| story/NOTES.md | 22,575 | 169 |
| story/ch1.json | 10,485 | 451 |
| story/ch10.json | 16,002 | 603 |
| story/ch11.json | 28,927 | 1,091 |
| story/ch2.json | 9,145 | 393 |
| story/ch3.json | 9,973 | 420 |
| story/ch4.json | 9,813 | 433 |
| story/ch5.json | 13,355 | 529 |
| story/ch6.json | 11,463 | 479 |
| story/ch7.json | 8,988 | 420 |
| story/ch8.json | 9,921 | 455 |
| story/ch9.json | 8,993 | 429 |
| story/check_numbers.py | 5,502 | 137 |
| tickets/README.md | 9,508 | 98 |
| tickets/index.html | 75,718 | 1,059 |
| tickets/sim.test.mjs | 11,376 | 162 |
