# Chorus 夜间工作计划（2026-12-14）

## 三条硬规则（Bo 睡前定的，不可更改）
1. 不碰钱和账单：不购买、不订阅、不开通付费项、不填支付信息、不改套餐或账户设置。
2. 联网只读：只搜索和阅读。不发邮件、消息、帖子，不注册，不提交表单。不写 Gmail / 日历 / Notion / Drive。
3. 产出只留在 Bo 自己的账号和 `~/Code/chorus/design-v2/`。只新增文件，不修改、不删除已有文件。不公开、不分享。

## 模型分工
- Fable（主会话）：整体设计、统稿、最后核对。
- Opus 子代理：概念美术页、可玩小样。
- Sonnet 子代理：第 1–11 章剧本数据草稿；全文一致性与算术复核。
- Haiku 子代理：文件清点、JSON 校验。

## 关键位置
- 设计圣经 v2（Claude Doc）：https://claude.ai/artifact/Tvgf6oYBRDgbzB2jUYRPEV ，doc id `da0c76e2-fbc7-44c0-92a5-d8b505a739b6`
  - 标签页正文节点：总览 `49b89c40-3352`，故事 `7df21be8-1db8`，反派 `beb407e6-4d3b`，能力 `dde31f0b-2258`，人物 `61beeff1-75e4`，场景 `04b6073d-0b46`，美术 `baa66cb8-ec70`，工具 `e7de5b3e-89a2`，玩家视角 `0ca75a6d-58ff`
- 原设计（只读副本）：`/mnt/user-data/uploads/chorus/AGENTS.md`、`godot/story/ch0.json`
- 子代理产出：`/home/claude/out/art/`、`/home/claude/out/tickets/`、`/home/claude/out/story/`、`/home/claude/out/review/`
- Mac 上的落点：`/Users/bozhong/Code/chorus/design-v2/`（已获写入权限）

## 主清单（01:45 状态）
- [x] 找回原设计
- [x] 调研工具与 AI 前沿
- [x] 圣经九页全部写完，另加第十页「关键场景台词」（三场戏的初稿，节点 `25c2f0e2-793a`）
- [x] 独立复核（Sonnet）：64 条意见，高、中级已改进圣经。处理情况见 `design-v2/review/APPLIED.md`
- [x] 概念美术页：已发布为私有页面 https://claude.ai/artifact/1DUHZp5zexBhe4V9xpn7te （slug `01bdbd97-d8bf-4b7a-b1ec-87f804f6fbe3`，version `1797229979-b030`）
- [x] 可玩小样「四十七张工单」：已发布为私有页面 https://claude.ai/artifact/KHxJNqiGAhwxCCenywhnB9 （slug `942279cd-2504-4878-978b-443e0e133700`）
- [x] 第 1–11 章剧本数据草稿，并已按复核后的圣经同步过一轮
- [x] 圣经离线副本 `BIBLE_v2.md` 与 `AGENTS_v2_addendum.md`
- [x] 文件清单与校验 `MANIFEST.md`（Haiku），全部通过
- [x] 以上文件都已写进 Mac 的 `~/Code/chorus/design-v2/`

## 第二段做完的事（重置前）
- [x] 概念美术第二轮（Opus）：04 隧道、09 排练厅、05 的浪重画。之后我把 07 和 10 的界碑也改成了 60 m 间距（07 画面里 4 根，10 的取景里 1 根）。已重新发布，当前 version `1797231105-fc08`。`art/` 的源码（`src/`、`tools/`）也写进了 Mac。
- [x] 任务 B（Sonnet）：第0章布局数据 `layout/nanbu_ch0.json`，722 条，校验 32/32。已写进 Mac。抽取时发现的十处不一致在 `layout/README.md` 第 9 节，没有替 Bo 改。
- [x] 关键场景同步（Sonnet 执行，Fable 抽查并改结构）：`story/ch5.json`、`ch10.json`、`ch11.json`，69 句台词逐字核对。抽查时改了三处结构，写在 `story/NOTES.md` 第八节：ch11 先签字厅后海堤、同一件事不讲两遍、印章改成开场亮两枚；ch10 的抉择接上了两场戏；ch5 的抉择挪进了场景中间。听证会日期统一成「二十七天后，签字日的前一天」。
- [x] `BIBLE_v2.md` 补上「关键场景台词」一章；`KEY_SCENES.md` 单独放了一份。
- [x] 在线文档：总览页交付物表更新；「关键场景台词」页和「故事线与冲突」页同步了上面的改动。

## 第三段做完的事（03:10）
- [x] 第 1 章白盒布局草案（Sonnet）：19/19 校验，已写进 Mac。格子数照尺寸算是 18,000，不是「几千」，写进了总览页留给 Bo 选。
- [x] 第二个可玩小样「您平时走左边的」（Opus，两轮）：私有页面 https://claude.ai/artifact/UNMoZUwYv2RrefdW1Amb5k （slug `dda22ee2-a022-4f9c-960f-bb954fc9bf8b`，version `1797235254-a77a`）。文件在 `reef/`，第一版留在 `reef/v1/`。
  - 第一版（对称的左右岔口）不成立：提前两个岔口写定时，对「七成交替」的人任何预测器上限 53%。
  - 第二版（不对称的岔口）成立但不够好玩：走近路的人 11 步猜中 11 步；有效打法很窄（到岸 76%，用第二次 2%）；「看浪」没用。测试 17 过 1 不过，不过的是设计目标。
  - 结论和对圣经的三处修改建议写进了「玩家视角与删减」页最后一节，「可预测度」一节开头加了一句指向它。圣经原文没改，留给 Bo。
- [x] 根目录 `README.md`、`MANIFEST.md`、`BIBLE_v2.md` 都已更新并写进 Mac。

## 第四段做完的事（04:00）
- [x] 独立复核三场关键戏（Sonnet）：`review/REVIEW_KEY_SCENES.md`，24 条。我自己写错的十来条已改（齐声念的数改成 40.92 / 118.26 / 77.34，印章旁白不再数「第几枚」，平在她摘眼镜以后改到公告屏上说话，等等），其余留给 Bo，清单在 `review/APPLIED_KEY_SCENES.md`。
- [x] 人物卡与口吻检查（Sonnet）：`npc/`，26 张人物卡、十种机器人、`voice_lint.py`。按原版第0章把安对陆遥的称呼统一成「你」，第4章命题编号排回顺序。剩 26 个复核项留给 Bo。
- [x] `AGENTS_v2_addendum.md` 加了第 20 节（后半夜的更新）。
- [x] 以上都已写进 Mac，`MANIFEST.md` 79 个文件，检查全部一致。

## 第五段做完的事（03:55）
- [x] 第二个小样的第三轮（Opus）：巡检站画在地图上。六个目标全部达成，测试 24 项全过。结论：比第二版清楚，但一句口诀就能赢，适合做成第8章的一场戏，不适合做成贯穿全程的系统。已重新发布（slug `dda22ee2-a022-4f9c-960f-bb954fc9bf8b`，当前 version `1797238320-ccb6`），`reef/` 是第三版，`reef/v1/`、`reef/v2/` 是前两版。结论写进了圣经「玩家视角与删减」页最后一节（在线和离线）、总览表、`AGENTS_v2_addendum.md` 第 20 节。
- [x] 03:46 前后这个会话的服务进程重启过一次，后台代理自动续上了，工作区文件没有丢。
- [x] 全部写进 Mac。`MANIFEST.md`：82 个文件，检查全部一致。

## 第六段（04:10）
- [x] 在线文档和离线副本逐页对了一遍（Sonnet）：十页里三处小差异，已补齐。报告 `review/DRIFT_REPORT.md`。是逐段读的，不是机器对齐。
- [x] 为下一项把原型的完整 `src/`（12 个文件）、`style.css`、`serve.py`、`index.html` 只读地取到了 `/mnt/user-data/uploads/chorus/`。没有改 Mac 上的任何原文件。
- [x] 试过：原版第0章原型可以在工作区的无头 Chrome 里跑起来（WebGL2，three.js 0.170 本地副本在 `/home/claude/work/ch1test/node_modules/three/`）。

## 第七段做完的事（05:05）
- [x] **第1章可玩白盒（Opus）**：`ch1-proto/`，42 个文件，已写进 Mac。能从标题卡玩到结局卡。自动通关测试 27 项全过：代理跑过一次，我在 Mac 的目录结构下又跑了一次，结果一样（`ch1-proto/test/last_run.txt`）。原型的 `src/` 没有动。
  - 主要产出之一是 `ch1-proto/DATA_ISSUES.md`：两种数据格式缺的是时间和状态。
  - 一个设计上的发现：第0章 24–60 °C 的热读色板下，29 °C 和 33 °C 几乎分不出来，第1章「一层楼里只有一格是暖的」这个画面不成立。写进了总览页，没有改色板。
- [x] 总览页（在线和离线）、根目录 `README.md`、`AGENTS_v2_addendum.md` 第 20 节、`MANIFEST.md` 都已更新。清单 125 个文件，检查全部一致。

## 续跑清单（05:25 的定时续跑）
1. 核对状态：`python3 -I /home/claude/tools/make_manifest.py` 应该是 `ALL OK`（约两分钟）。
2. 不再开新的任务。计划里的事都做完了。没做的几样和原因：「四十七张工单」第二关、可预测度第四轮（不改变 Bo 要做的决定）；给人物画脸（程序画不好）；UE 的任务 C（这里没有引擎，写了也没法跑）；按 `DATA_ISSUES.md` 改两种数据格式（那是 Bo 要先点头的事）。
3. 两份复核、`DATA_ISSUES.md`、`npc/README.md` 里留给 Bo 的条目不要动。
4. 如果 05:25 之前已经发过最后的说明，这一次只需要确认状态，简短说一句就结束。

## 05:30 定时续跑的结果
- [x] `make_manifest.py`：125 个文件，`ALL OK`。
- [x] Mac 上的 `design-v2/` 和工作区的副本逐个对过 34 个主要文件的大小，一致。补写了三张第一轮留下的旧截图（`art/shots/` 的人物阵容、机器人图鉴、色彩脚本）。
- [x] 没有开新任务。夜间工作到此结束。

## 用量与模型的安排
- 02:05 改了主意：Bo 的原话是整晚不要停，所以没有等到重置，直接开了一个 Opus 任务（第二个小样）。一次只开一个大任务，不并行开 Opus。
- 05:25 的定时续跑：读本文件，接着「进行中」和「续跑清单」往下做。
- 我看不到用量和账单设置。如果 Bo 的账号开了「超出套餐后按量计费」，撞上限会产生费用，所以宁可慢。

## 给续跑的提醒
- 无头 Chrome 启动时会自己尝试连 accounts.google.com，被代理拦截。这件事已经告诉过 Bo。能不启动浏览器就不启动。
- `publish_files` 重新发布时必须带 `slug` 和 `base_version`，并且先 `list_files`。
- 不要改 `AGENTS.md`，不要改仓库里任何已有文件。
- 三条硬规则不变：不碰钱和账单；联网只读；产出只放在 Bo 自己的账号和 `design-v2/`，不公开、不分享。
