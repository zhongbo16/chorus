# 《齐声 CHORUS》第 8 章「北岸」· Godot 4.8 工程

第一人称，近未来（2045，南埠北岸的电厂兼算力厂，夜里，小雨）。玩家是陆遥：过海、进厂、读四个数把热账算平、
在排练厅见程曜和她自己的两千一百一十二个副本、离场。厂里的系统从不威胁人，它只是把每一张工单都做好。

- 怎么玩、每个系统是什么、键位、测试怎么跑：`README.md`（长，按需要读章节）。
- 设计：`DESIGN.md`（第一轮）、`DESIGN_V2.md`（北岸 2.0：三层地图、工单、四套系统、预测、第 D 步）。
- 改进循环的工作区：`loop/`（`loop/README.md`）。

## 结构
- `scripts/chapter.gd` 整章流程；`systems.gd` 设备、感知、四套系统、工单总线的宿主；`tickets.gd` 工单总线；
  `bots.gd`、`robots.gd` 机器人；`plant.gd` 走法和分区；`interact.gd`；`hud.gd`；`predict.gd` 厂里的预测接线；
  `reef.gd` 过礁；`tour.gd` 截图机位。
- 字：`chapters/ch8/story.json`（`tools/story_spec.json` 是同一份措辞的对照，校验器会比）。
- 位置：`chapters/ch8/layout.json`，由 `tools/gen_layout_ch8.py` 和 `tools/gen_v2*.py` 生成，不要手改。
- 规则数字：`chapters/ch8/systems.json`。
- 测试：`tests/test_ch8.gd`（全部）、`tests/test_<名字>.gd`（一个进程一组，`--test --v2=<名字>`）。

## 规矩（硬的那部分由权限设置和过关检查拦着，这里是为了让你少走弯路）
- 不用 `class_name`；`preload` 常量；节点在代码里搭。`.gd` 里不写中文（测试也不写，期望的字放 JSON）；
  代码里不写坐标、不写规则数字。
- 不改：`scripts/reef_core.gd`、`plant_core.gd`、`plant_text.gd`、`ticket_form.gd` 和它们的测试与对拍向量；
  `tools/validate_ch8.py`；`project.godot`；`main.tscn`；所有 `.command`、`.sh`；`DESIGN*.md`。
- 不加会伸到游戏外面的调用（开进程、联网、读写 `res://` 和 `user://` 以外的文件、动态执行代码）。
- 机器人不伤人。眼灯只有青、琥珀、粉。全关唯一的红灯在烟囱顶上。
- 过礁那一段（`scripts/reef.gd`、`story.json` 的 `reef` 和 `intro`）作者还在考虑要不要缩短或删掉。
  在他决定之前，不要改礁上的玩法和字。
- 每一处改字记进 `loop/STORY_CHANGES.md`。

## 跑测试
在改进循环里只用启动脚本给的 `gd` 命令（`gd` 不带参数看用法）。自己在终端里手动跑：
`Godot --headless --path . --fixed-fps 60 -- --test --v2=<名字>`；数据校验：`python3 tools/validate_ch8.py`。
