# design-v2

2026-12-14 夜里由 Claude 生成的《齐声 CHORUS》v2 设计文件。这个文件夹里的东西都是新增的，没有改动仓库里任何已有文件。

主文档是一份在线的 Claude Doc：「齐声 CHORUS：设计圣经 v2」
https://claude.ai/artifact/Tvgf6oYBRDgbzB2jUYRPEV

三个可以直接打开的页面（都是私有的，只有作者能看）：
- 概念美术页：https://claude.ai/artifact/1DUHZp5zexBhe4V9xpn7te
- 可玩小样「四十七张工单」：https://claude.ai/artifact/KHxJNqiGAhwxCCenywhnB9
- 第二个可玩小样「您平时走左边的」：https://claude.ai/artifact/UNMoZUwYv2RrefdW1Amb5k

| 路径 | 内容 | 状态 |
|---|---|---|
| `BIBLE_v2.md` | 圣经十个标签页的离线 Markdown 副本 | 以在线文档为准 |
| `KEY_SCENES.md` | 三场关键戏的台词初稿（第5、10、11章），和在线文档「关键场景台词」页相同 | 初稿，台词应该由作者自己改写 |
| `AGENTS_v2_addendum.md` | 给编码代理的精简交接，章节号接着 `AGENTS.md` 从第 10 节开始 | 还没有合并进 `AGENTS.md`，由作者决定 |
| `story/ch1.json` … `ch11.json` | 第 1–11 章剧本数据，格式沿用 `godot/story/ch0.json` | 草稿。第5、10、11章已按 `KEY_SCENES.md` 同步 |
| `story/NOTES.md` | 新增的步骤类型、编出来的小细节、算术核对、开放问题；第七、八节是关键场景同步时改了什么 | |
| `story/check_numbers.py` | 重算剧本里所有公式 | 全部通过 |
| `layout/nanbu_ch0.json` | 第0章布局数据（`AGENTS.md` 的任务 B），从 `src/world.js` 抽取，722 条 | `python3 validate_layout.py ~/Code/chorus`，32 项通过 |
| `layout/README.md` | 布局数据的字段、坐标约定、抽取时发现的十处不一致（第 9 节） | 不一致只列出，没有改 |
| `layout/nanbu_ch1_draft.json` | 第1章公司骨灰楼的白盒草案，同一个格式，135 条 | 草稿，尺寸大多是猜的。`python3 validate_ch1.py`，19 项通过 |
| `layout/README_ch1.md` | 第1章草案的平面图、每个数字的来源、十三个开放问题 | |
| `ch1-proto/` | **第1章可玩白盒**。用 `story/ch1.json` 和 `layout/nanbu_ch1_draft.json` 两份数据，在第0章原型的引擎代码上搭的（引擎文件是复制的，仓库里的 `src/` 没动）。`cd ch1-proto && python3 -m http.server 8123`，然后在 Chrome 里打开 http://localhost:8123/ | 能从标题卡玩到结局卡。自动通关测试 27 项通过（结果在 `ch1-proto/test/last_run.txt`） |
| `ch1-proto/DATA_ISSUES.md` | 搭白盒时发现的数据问题：8 处补丁、21 处靠代码约定处理的，以及对两种数据格式的修改建议 | 原始数据没有改，补丁打在 `ch1-proto/data/` 的副本上 |
| `art/index.html` | 概念美术页的离线副本，双击可开。按 T 切换可见光与热读 | |
| `art/src/`、`art/tools/` | 概念美术页的源码和构建脚本（`python3 tools/build.py` 重新拼出 `index.html`） | |
| `art/shots/` | 两张总览图、人物阵容、机器人图鉴、色彩脚本的截图 | |
| `tickets/index.html` | 可玩小样，双击可开 | |
| `tickets/sim.test.mjs` | 小样的模拟核心测试，`node sim.test.mjs` | 23 项通过 |
| `reef/index.html` | 第二个可玩小样，第8章的桌面版，试「游戏预测你」这个机制。双击可开 | 第三版。三轮的结论见 `reef/README.md` |
| `reef/sim.test.mjs` | 小样的模拟测试，`node sim.test.mjs`，约一分钟 | 24 项通过 |
| `reef/v1/`、`reef/v2/` | 前两版，留作记录。第一版机制不成立，第二版打法太窄 | 各有一项设计目标没达成，测试会照实报 1 failed |
| `npc/characters.json`、`npc/robots.json` | 26 张人物卡和十种机器人的行为表：知道什么、想要什么、不说什么、口吻规则、在哪几章出现。台词只收录已有的原文，带出处，没有新写一句 | 草稿。`python3 validate_npc.py --bible .. --story ../story --ch0 ~/Code/chorus/godot/story/ch0.json` |
| `npc/voice_lint.py` | 检查第1–11章每个说话人有没有守住自己的口吻 | 508 句，0 个错误，26 个要作者看的地方，列在 `npc/README.md` |
| `review/REVIEW.md` | 独立复核报告 | |
| `review/APPLIED.md` | 哪些复核意见已经改进圣经，哪些留给作者 | |
| `review/REVIEW_KEY_SCENES.md`、`review/APPLIED_KEY_SCENES.md` | 三场关键戏同步进剧本后的独立复核（24 条），以及改了哪些、留给作者哪些 | |
| `review/DRIFT_REPORT.md` | 在线文档和离线副本逐页比对的结果：十页里三处小差异，已补齐 | 逐段读的，不是机器对齐 |
| `godot-ch8/` | **第8章「北岸」的 3D 版，Godot 4.8 工程。** 双击 `godot-ch8/Play.command` 就能玩。整章都在：过礁、北岸、厂区五个读数和热账、程曜的预答、控制台和副本、两扇门、插曲「谱」、结局卡、档案。关卡和台词都是数据（`chapters/ch8/`），代码里没有中文和坐标 | 自动测试 86 项通过，含四种打法的完整通关、创造模式和预测核心对拍。12 月 15 日在作者的 Mac 上以创造模式启动成功，约 110 帧；声音还没人听过 |
| `godot-ch8/创造模式.command` | 双击直接进创造模式：不计时、没有失败，F 飞行，M 地图，L 工作灯。只想看关卡的时候用 | |
| `godot-ch8/MAP.png` | 这一章的俯视地图，由 `tools/make_map.py` 从 `layout.json` 画出来。隐藏内容也画在上面 | |
| `godot-ch8/DESIGN.md` | 这一章的设计：六条「饱满线」、流程、谜题链、人物交互、隐藏内容、我替作者做的十四个决定 | 圣经的「第8章 3D 版设计」标签页是同一份 |
| `godot-ch8/DATA_ISSUES.md` | 搭建时发现的数据问题和新增的键，十五条 | |
| `NIGHT_PLAN.md` | 当晚的工作计划、硬规则、模型分工、做到哪了 | |
| `MANIFEST.md` | 文件清单与校验结果 | |

给编码代理：先读仓库根目录的 `AGENTS.md`，再读 `AGENTS_v2_addendum.md`。v2 的内容还没有合并进 `AGENTS.md`，合并前请先问作者。
