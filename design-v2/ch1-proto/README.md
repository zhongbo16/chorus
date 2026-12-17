# 《齐声 CHORUS》第1章「清算中」· 可玩白盒

用两份数据文件搭出来的第1章：`data/ch1.json`（剧本）和 `data/nanbu_ch1_draft.json`（公司骨灰楼布局）。
关卡和剧情都没有手写在代码里：几何、灯、碰撞、温度、读数点、人物、机器人路线来自布局文件；所有屏幕上的台词、旁白、面板、结局卡来自剧本文件。引擎部分复制自第0章原型。

目的是验证这两种数据格式够不够搭一章。结论在最后一节。数据上的每一处问题和修改见 `DATA_ISSUES.md`。

## 怎么运行（Mac）

```bash
cd ~/Code/chorus/design-v2/ch1-proto && python3 -m http.server 8123
```

然后在 Chrome 里打开 http://localhost:8123/ 。
不需要联网，也不需要 npm。Three.js 0.170.0 在 `vendor/` 里。页面不会请求本文件夹以外的任何东西，也不用 localStorage / cookie。

自动测试（需要 `pip install playwright`，不需要 `playwright install`，用本机 Chrome）：

```bash
python3 test/playthrough.py --chrome "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --ch0 ../layout/nanbu_ch0.json
```

改了数据原件以后，重新生成副本：`python3 tools/patch_data.py ../story/ch1.json ../layout/nanbu_ch1_draft.json`。

## 操作

和第0章一样：WASD 移动 · 鼠标看（或方向键）· Shift 跑 · C 蹲 · 空格 跳/攀 · **E** 互动（按住读数）· **T** 热读 · **Q** 摘下/戴上接口 · Esc 暂停。
第1章新增：读数完成后先**猜数量级**（按 1–4 或点按钮），然后才出结果；抉择按 1 / 2。电梯口按 E 换楼层。失败画面按 R 从最近的读数点重来；结局卡按 Enter 继续自由走动。

流程：大堂出生 → 电梯到 14 层 → 中枢 → 走廊 B 东端 → 量空闲格 B-0417 → 等到 02:10（时间 15 倍速，约 2 分钟）→ 量宁海格 B-0388（热读：整层 29 °C，只有它 33 °C）→ 看工单 → 账 → 抉择 → 陆衡从走廊另一头走过来 → 结局卡。

调试（浏览器控制台）：`__game.setClock('02:10')` 直接跳到 02:10；`__game.game.graceT = 1e9` 机器人暂时看不见你；`__game.story.flags`；`__game.world.stats`；`await __game.smokeLayout('路径')` 把任意布局文件加载到一个丢弃的场景里。

## 做了什么

**新模块**

| 文件 | 内容 |
|---|---|
| `src/layout.js` | 布局加载器。读任何符合 `nanbu_ch0.schema.json` 的文件：地面 / 道具 / 建筑 / 招牌（画布贴图）/ 天空 / 海面 / 碰撞盒 / 实例化道具（InstancedMesh）/ 散布（状态灯点云、积水）/ 人物（parts）/ 灯（8 盏灯池）/ 出生点 / 机器人出生点 + 路线（带楼层高度）/ 读数、交谈、查看点 / 标记（电梯配对、时间触发的热源）。也能加载 `nanbu_ch0.json`（只做了冒烟测试，第0章不能通过它玩）。 |
| `src/script.js` | 剧本执行器。intro、读数（按住 E）、`all_read`、账、工单、`ending`、结局卡、交谈、查看、失败画面；步骤 `pause an yao sys data npc listen ping ping_public ping_label phone ledger panel ticket yao_if phase choice branch end`，外加 `o3 jie qi copy care_single`（第1章没用到，按“某人说一句”显示）。`mental_mode: magnitude_guess` 的数量级猜测。没实现的步骤类型不会崩：当旁白显示文字、控制台警告、记进 `__game.story.unknownSteps`。 |
| `src/ui_ch1.js` | 第1章多出来的 HUD：数量级猜测、抉择、工单面板、灰色平标签、钟面。 |
| `src/defaults.js` | 第1章数据没有提供的 UI 文字，原样取自第0章原型（接口状态、脑温提示、读数提示、护送条等）。 |
| `ch1.css` | 上面几样的样式（`style.css` 原样不动）。 |
| `tools/patch_data.py` | 从原件生成 `data/` 副本并打补丁（见 DATA_ISSUES.md）。 |
| `test/playthrough.py` | 自动通关测试。`test/probe.py` 是开发时用的单次加载检查。 |

**没有实现的**

- 第1章用不到、只在后面章节出现的步骤：`record`、`notebook`、`death`、`predict`、`seals`、`arm_write`、`jump`（以及 ch11 的 `endings`）。按上面的规则降级显示。第1章本身用到的步骤全部实现，测试里 `unknownSteps` 为空。
- 第0章 `ch0.json` 不能通过这套代码游玩（加载器能加载它的布局，但没有接第0章的烟囱、雨、海面温度场）。
- `place` 文字没有用（位置全部来自布局）；第1章没有 `roam` 段，结局卡之后只是自由走动，陆衡可以交谈。
- 线槽 / 梯子不能爬（数据里没有竖向通行）；没有天花板（数据里没有）；机器人不会坐电梯。
- 宁海格 02:10 之后一直保持 33 °C，没有“90 秒后又睡下”（数据只写了“02:10 起 33 °C”）。

## 复制来的引擎文件

| 文件 | 和第0章原件字节一致？ | 改了什么、为什么 |
|---|---|---|
| `src/player.js` | 是 | — |
| `src/physics.js` | 是 | — |
| `src/input.js` | 是 | — |
| `src/hud.js` | 是 | — |
| `src/thermal.js` | 是 | — |
| `src/audio.js` | 是 | — |
| `src/textures.js` | 是 | — |
| `style.css` | 是 | — |
| `src/robots.js` | 否（9 行） | 第0章所有机器人都在 y = 0。这栋楼有 0 m 的大堂和 52 m 的 14 层，所以加了 `y0`（楼层高度，来自布局的 `robot_spawn.pos[1]`）：出生 / 绘制高度、眼睛高度、“玩家在不在台子上”的判断、避障高度带都相对 `y0`；看见玩家、安的位置同步、清洁机器人上报三处加了“同一层（高差 ≤ 2.5 m）”的条件，否则楼管会被 52 m 之上的同步叫去撞墙。数值、状态机、眼灯颜色（青 / 琥珀 / 粉，没有红）都没动。 |
| `src/main.js` | 否（大改） | 原件把第0章写死了：`buildWorld()`、`robots.add(...)` 的路线、机器人台词、失败画面文字、烟囱瞄准、雨。改成：读两份数据；`buildLayout()` 建场景；机器人从布局生成、台词从剧本 `robots.lines`；失败画面从剧本 `fail`；UI 文字从 `defaults.js`；去掉雨和烟囱辅助瞄准，热读射线 80 m；加电梯、灯池更新、钟面、调试钩子（`setClock`、`aimAt`、`smokeLayout`、帧时间）；安的两句接口台词不显示（第1章没有）；室内把第0章的雨声调成“屋檐下”。主循环、接口开关、脑温、同步、暂停、重来的逻辑照原样。 |
| `index.html` | 重写 | 同样的元素 id；importmap 指向 `./vendor/`；标题卡、结局卡、失败按钮的文字改由剧本填；加了工单面板、猜测 / 抉择框、平标签。 |
| `src/world.js`、`src/story.js`、`src/rain.js` | 没有复制 | 分别被 `layout.js`、`script.js` 取代；室内没有雨。 |

## 测试结果（headless Chrome + SwiftShader，原样贴出）

```
 1. PASS  title card shows ch1.json title text  -- 第1章「清算中」
 2. PASS  18,000 corridor niches are instanced (6 InstancedMesh of 3,000, plus the 400-niche wall)  -- stats {'entities': 135, 'meshes': 72, 'instanced': 7, 'instances': 18400, 'points': 16608, 'colliders': 42, 'lights': 41, 'skipped': {}}
 3. PASS  intro plays (sys line from ch1.json intro)
 4. PASS  lift: E at the lobby lift gate puts the player on floor 14  -- prompt "E · 乘电梯 · 14 层", y=52.0
 5. PASS  walk lift hall → hub → corridor B (real W/Shift keys)  -- pos [45.26, 52, -0.0]
 6. PASS  reach the idle niche B-0417 at the east end  -- pos [58.73, 52, -0.62], clock 01:45
 7. PASS  idle read: hold E → magnitude guess appears first (mental_mode magnitude_guess)  -- options ['1 0.001–0.01 W', '2 0.01–0.1 W', '3 0.1–1 W', '4 1–10 W'], picked 3
 8. PASS  idle read result shows (data line from ch1.json)  -- 邻格 B-0417 · 48 V × 0.06 A
 9. PASS  thermal at B-0388 before 02:10 is 29 ± 0.5 °C  -- 29.0 °C at clock 01:47
10. PASS  active niche cannot be read before 02:10  -- prompt "宁海数据格 · 02:10 苏醒 · 01:48"
11. PASS  thermal at B-0388 after 02:10 is 33 ± 0.5 °C, neighbour B-0417 still 29  -- B-0388 33.0 °C (its nameplate 29.0 °C), B-0417 29.0 °C, clock 02:10
12. PASS  thermal view screenshot has the warm niche under the crosshair (33 °C)  -- 33.0 °C from 2.8 m
13. PASS  active read after 02:10: guess, then result and the yao_if line for "idle read first"  -- guess shown True, options ['1 0.1–1 W', '2 1–10 W', '3 10–100 W', '4 100–1000 W'], picked 2, result line True, yao_if line True: 十四倍。整层楼只有它醒着。
14. PASS  a robot (导览员) seeing the player raises detection  -- max detection 0.25, detect bar opacity 1
15. PASS  being escorted ends in the failure screen (fail.audit)  -- escort bar "被关怀中 · 车辆到达 14s · 跑出视线可以甩开", title "您的访问已被妥善记录。"
16. PASS  R retries at the last reading point (active check_pos)  -- pos [58.9, 52, -0.7], check_pos [58.9, 52.1, -0.7]
17. PASS  ticket read shows the ticket panel with the grey ping_label
18. PASS  objectives completed in order idle → active → ticket  -- ['idle', 'active', 'ticket']
19. PASS  ledger panel (ch1.json ledger) appears after all reads
20. PASS  choice records its flag (option 1 → ch1_forced = true) and plays the branch  -- options ['1 当场强行读取第二行', '2 留到拿到 03 之后'], flags {'guess_idle': True, 'guess_active': True, 'ch1_second_line': 0, 'ch1_forced': True}
21. PASS  ending: 陆衡 walks in and speaks (ch1.json ending)  -- 陆衡 at 3.4 m
22. PASS  ending phone message (ch1.json) appears
23. PASS  end card appears with ch1.json endcard text
24. PASS  nanbu_ch0.json loads through the layout loader without exceptions  -- {"entities": 722, "meshes": 699, "instanced": 5, "instances": 187, "colliders": 166, "lights": 13, "reads": 3, "talks": 3, "looks": 5, "robots": 5, "spawn": true, "skipped": {"roof": 5}, "warnings": []}
25. PASS  every step type in ch1.json is implemented  -- []
26. PASS  no console errors
27. PASS  no requests to anything but the local server
frame time (headless SwiftShader, 960x540, corridor B looking east): median 120 ms, p95 132 ms over 34 frames
console warnings: 4 | first: [.WebGL-0x3dcc00379000]GL Driver Message (OpenGL, Performance, GL_CLOSE_PATH_NV, High): GPU stall due to ReadPixels

27 passed, 0 failed
exit code 0
```

测试怎么操作：点击开始按钮、W / Shift 走路、E（电梯、按住读数）、T（热读）、数字键（猜测、抉择）、R（重来）都是真实按键。瞄准用钩子直接设 yaw/pitch（headless 里鼠标视角不好用）；走路时把 `graceT` 设大让机器人不看（第0章 AGENTS.md 里的调试办法）；02:10 用 `setClock('02:10')` 代替等待；被看见 / 失败那一项用钩子把玩家放到导览员面前，然后真的站着等它发现、追上、护送 14 秒到失败；第0章布局冒烟测试用 `smokeLayout()`。浏览器配了一个不存在的代理，除了本机服务器什么都连不上，测试同时记录并检查了每一个请求。

截图在 `shots/`：`01_lobby`、`02_corridor_visible`、`03_corridor_thermal_0210`（准星下是 33 °C 的宁海格）、`04_clamp_reading`、`05_fail_escort`、`06_ending_lu_heng`、`07_endcard`。

**帧时间**：headless 下走廊 B 朝东看，960×540，中位数约 120 ms（约 8 fps）。这是 SwiftShader 软件渲染（CPU 模拟 GPU），**不代表 Mac 上的表现**，只说明场景能跑。主要开销：18,000 个实例格位（约 21.6 万三角形）、约 1.7 万个状态灯点、bloom。因为每帧 dt 封顶 0.05 s，软件渲染下游戏时间比真实时间慢约 2.5 倍，测试里所有等待都按这个放宽了。

## 已知问题

- **热读里 29 °C 和 33 °C 差别很小。** 第0章色板 24–60 °C，两个温度都在最暗的紫色段，宁海格只是稍亮的一块，主要靠准星读数。照规格没改。
- **宁海格的铭牌（29 °C）盖住格子正面上面 10 cm**，准星对着格子中心偏上会读到 29 °C。
- **护送条写着“车辆到达”**（第0章原话，第1章没给自己的版本），和失败画面“楼管替你登记”对不上。
- **陆衡从 56 m 外走过来**，“脚步声”之后最多要等 45 秒（玩家可以迎上去）。玩家要是在走廊 A / C 里，他会径直穿过格架。
- **电梯厅的导览员**几乎一出电梯就看见你；加上安每 12 秒同步一次位置，这里最容易失败。
- 三个读数点只隔 20–30 cm，HUD 标记叠在一起。
- 大堂偏暗（灯强度 12 是布局猜的数），没有天花板。
- 清洁机器人上报时那句旁白用的是第0章的原话。
- 抉择解析 flag 靠正则读说明文字（见 DATA_ISSUES C1）。

## 数据够不够？（老实说）

**基本够，但只是因为加载器和执行器替数据做了不少决定。** 两个文件加起来，一行关卡代码、一句台词都不用写，就能从大堂走到结局卡；布局的位置、温度、碰撞、路线、读数点都直接能用，校验过的数字（门洞宽度、站位不压墙）在实际走的时候也成立。剧本里的文字一个字没改就全用上了。

真正缺的是**时间和状态**，都是“写在文字里、程序读不到”的东西：02:10 这个时刻、时间怎么走、陆衡什么时候出现、`all_read` 之后什么触发结局、抉择设哪个 flag、机器人什么时候停止怀疑。8 处补丁里 4 处是这一类，另外 4 处是电梯的标签和朝向。还有一些我没补、靠约定处理的（地面在高处要有碰撞、工单格式、护送类型对应哪个失败画面），列在 DATA_ISSUES C 节。

建议改的地方：

**剧本格式**
1. 抉择的选项写成结构化的：`{label, note, set: {ch1_forced: true}}`，别让 flag 藏在说明文字里。
2. 加一个钟面：`clock_rate`（或者明确写“这里时间跳到 02:10”的步骤），读数加 `available_from` / `until`。
3. 交谈点、人物加 `appear: "ending"`（或 `appear_after: <步骤/flag>`），结局加触发条件（`ending_trigger`），不要默认“全部读完就结局”。
4. `ticket` 的字段定下来一种写法（现在 NOTES 和 ch1 两种），说清楚“第二行”指哪一行。
5. 每章写全自己的 `interface`、`robots.lines`（按机器人 id 或类型）、`fail` 与护送类型的对应、护送条文字；或者明确规定“缺了就继承第0章”，并删掉不适合继承的（安的雨天台词、“车辆到达”）。
6. `guess` 的 `tol` 在数量级模式下要么去掉，要么写清楚含义。

**布局格式**
1. 加楼层 / 电梯类型（`lift`：两端、标签、出口朝向），不要靠两个同 role 的 marker 配对。
2. 地面加 `walkable: true`（或直接给 `collide`），并加天花板。
3. 时间触发的温度写成字段：`temp_schedule: [{from: "02:10", temp_c: 33}]`，直接挂在那一格上，而不是另放一个 marker 靠坐标对上。
4. 人物加 `hidden_until` / `appear` 和走位（起点、终点、速度）。
5. 读数点加 `aim_target`（准星要瞄的面）和 `stand_pos`，和 `check_pos`（重来点）分开；铭牌这类贴在热源表面的东西要么跟着热源变温，要么让出准星。
6. `scatter` 写明温度（或明确“继承 per_instance_of”）。
