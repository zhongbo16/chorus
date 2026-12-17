# 第0章街区布局数据（任务 B）

把 `src/world.js`（第0章所有几何、灯光、温度）、`src/main.js`（机器人出生点和路点）和 `godot/story/ch0.json`（读数点、交谈点、查看点）抽成引擎无关的数据，供任务 C 的 UE 编辑器脚本 `build_nanbu_ch0.py` 读取。

| 文件 | 用途 |
|---|---|
| `nanbu_ch0.json` | 布局数据本体（`meta` + `entities`），共 722 个条目 |
| `nanbu_ch0.schema.json` | JSON Schema（draft 2020-12 的一个子集） |
| `validate_layout.py` | 纯标准库校验脚本，32 项检查，当前全部 PASS |
| `tools/` | 重新生成数据用的脚本（需要 node 和 python3，不需要联网，也不需要装包）。`validate_layout.py` 不依赖它们 |

按 AGENTS.md 的目标路径，交付时请把前三个文件复制到 `Chorus/Content/Python/layout/`。本次所有输出都写在 `/home/claude/out/layout/`，没有改动输入目录里的任何文件。

## 1. 怎么抽取的

`world.js` 里的坐标大量来自循环和辅助函数（`lamp()`、`hdb()`、`human()`、摊位的双重循环等），手抄容易漏。所以抽取分两步：

1. `tools/run_extract.sh` 把 `world.js` 复制到临时目录，只把它的三个 import 改成 `tools/` 下的记录型 mock（`three.mjs`、`physics.mjs`、`textures.mjs`），然后用 node 真正执行 `buildWorld()`。mock 记录每个对象的位置、旋转、几何参数、材质提示、温度，以及调用点的行号（用调用栈取得）。原始 `world.js` 没有被改动。
2. `tools/build_layout.py` 把记录归类（type / zone / role）、命名、编号，合并 `ch0.json`（读数 / 交谈 / 查看 / 烟囱目标 / 出生点）和 `main.js`（用正则解析 `robots.add(...)` 的字面量），写出 `nanbu_ch0.json`。

校验脚本不相信这条流水线：它直接对 `world.js` 的**文本**建一个独立的计数模型（见第 6 节），再和 JSON 比对。

## 2. 坐标和约定

- 单位米，角度弧度，温度摄氏度。原型坐标：Y 朝上，-Z 为北，+X 为东。
- `pos` 是形体的**几何中心**（Three.js 的 `box()` 助手函数里 `y + h/2` 已经算进去了）。
- `size` 是形体自身坐标系下、旋转之前的完整外形尺寸 `[x, y, z]`。平面 `size.z = 0`；水平放置的平面（地面、海面）写成 `[宽, 0, 深]`，不再带 `rot_x`。
- `rot_x / rot_y / rot_z` 只在非零时出现（Euler XYZ，和 Three.js 一致）。`rot_y = 0` 时平面朝 +Z（南）。只有 3 个条目带 `rot_x`（两条输水管、子午大厦顶环），1 个带 `rot_z`（炒粿条摊的机器人手臂）。
- UE 换算（AGENTS.md 第 1 节）：`UE(x,y,z) = (-proto.z*100, proto.x*100, proto.y*100)`。尺寸同样重排：`UE_extent = (size.z*100, size.x*100, size.y*100)`。偏航：`UE_yaw_deg = 180 - degrees(rot_y)`。验证：`rot_y = 0` 的平面朝原型 +Z（南）= UE -X；`rot_y = π/2` 朝东，对应 UE 偏航 90。这几条也写在 `meta` 里。
- 温度 `temp_c` 是原型赋给 `userData.temp` 的热读温度，原样保留。烟囱 312，灶台 78（灶火发光块 90），电缆柜 52，路灯灯头 55，淡化厂 46，齐声系数据中心 41，长庚系 39，天空 -20，海面 30.2。海面实际是逐顶点温度场（`seaTemp()`），`sea` 条目里用 `temp_field` 描述公式，不是单一温度。
- 图元之外的内容（贴图、窗户发光图、雨、雾、音频）不导出。

## 3. 条目字段

所有条目共有：

| 字段 | 必填 | 说明 |
|---|---|---|
| `id` | 是 | 稳定唯一，格式 `zone.role` 或 `zone.role_NN`（NN 是同 zone、同 role 下的创建顺序）。**永远不改名** |
| `type` | 是 | 见第 4 节的 19 种类型 |
| `name` | 是 | 中文显示名，编辑器里的 Actor Label |
| `zone` | 是 | 区域，任务 C 用来建大纲文件夹。取值：`hawker seawall promenade road hdb47 hdb48 hdb50 hdb52 causeway cable_enclosure boundary skyline north_shore sea sky` |
| `role` | 否 | 零件角色（`pillar`、`lamp_pole`、`stall_w0_sign` ……），`id` 的一部分 |
| `pos` | 是 | `[x,y,z]` 米，几何中心 |
| `size` | 视类型 | 见上。灯、读数点等没有体积的类型不带 |
| `shape` | 否 | `box plane cylinder sphere torus capsule figure group` |
| `rot_x/y/z` | 否 | 弧度 |
| `temp_c` | 否 | 热读温度 |
| `material` | 否 | 材质提示：`asphalt paver tile_floor concrete concrete_dark pillar metal dark_metal rail plastic_white table_top leaf trunk white fence_mesh puddle sea_water emissive sign_screen sign_neon sign_painted poster hdb_facade_windows …`，没有命名的用 `solid_RRGGBB` |
| `color` | 否 | `#rrggbb` 基色；发光体另有 `emissive`、`emissive_gain` |
| `text` | 否 | 招牌 / 屏幕上的文字（数组，一行一项） |
| `blink` | 否 | `{period_s, duty, phase}`，来自 `W.blinkers`。北岸附近浮标另有 `period_jitter_s: 1.0`（源码是 `2.5 + Math.random()`） |
| `flicker` | 否 | 烛火、空档摊位招牌 |
| `collide` | 否 | `{climb, occluder}`。有这个字段 = 原型里有对应的碰撞盒（`box()` 没写 `collide:false` 或显式 `addMeshCollider`）。碰撞盒就是该形体的包围盒 |
| `source` | 是 | 来源，如 `src/world.js:218 hdb() <- :234`：第一个行号是创建这个对象的那一行，`<-` 后面是调用它的外层行 |
| `asset` | 是 | `{mode, ref}`，替换槽，见第 7 节 |

类型专有字段：

| type | 额外字段 |
|---|---|
| `light` | `light: {color, intensity, distance_m, decay}`（对应 `PointLight(color, intensity, dist, 1.7)`） |
| `instanced_prop` | `instances: [{pos, rot_y?}]`、`count`（条目的 `pos` 是第一个实例的位置，`size` 是单个实例的大小） |
| `scatter` | `count`、`scatter`（种子、取值范围）、`positions_exact: false`（见第 5 节） |
| `roof` | `rect: {x0,x1,z0,z1,y}`，雨水遮挡区域，直接对应 `W.roofs` |
| `collider` | 不可见的 `addBox` 碰撞盒（`pos`/`size` 由 min/max 换算），带 `collide` |
| `figure` | `figure: {seated, apron, coat, pants, skin, hair}`、`parts`（身体各部分的局部坐标、温度）、`temp_head_c`；`has_collider_entry` 表示它的 0.6×0.6 碰撞盒另有一个 `collider` 条目 |
| `reading_point` | `key`、`hold_s`、`brain_heat`、`interact_radius_m`（2.0，来自 AGENTS 5.8）、`check_pos`（重来点）、`objective`、`anchor`（对应的设备机体条目 id） |
| `talk_point` | `key`、`who`、`radius_m`、`lines`、`anchor`（人物条目 id） |
| `look_point` | `key`、`label`、`radius_m`、`look_text`、`yao`、`anchor`，围挡另有 `seg_x`。烟囱目标 `look_stack` 另有 `targets`、`assist_deg`、`dwell_s`、`brain_heat` |
| `player_spawn` | `yaw_rad` |
| `robot_spawn` | `robot_type`、`robot_name`、`sentry`、`scan_amp_rad`、`yaw_rad`、`path_ref`、`waypoint_count` |
| `waypoint_path` | `robot_type`、`loop`（`cycle` 或 `static`）、`points: [{pos, look_yaw_rad?}]`、`spawn_ref`。机器人出生在第一个路点，循环巡逻 |
| `marker` | `world.js` 里的 `POS.plant / westDC / eastDC`，原型里没有任何地方引用，`used_by_prototype: false` |

## 4. 各类型数量

总计 722 个条目，其中 166 个带碰撞，机器人路点 17 个，实例化 / 散布共 187 个实例（车道虚线 40 + 海堤栏杆立柱 103 + 灵堂椅子 18 + 积水坑 26）。

| type | 数量 | 内容 |
|---|---|---|
| `sky` | 1 | 夜空穹顶 |
| `sea` | 1 | 海面（3200 × 1150 m） |
| `ground` | 19 | 柏油地面、步道铺装、两段人行道、斑马线条（8）、堤道路面、四座组屋架空层地砖、熟食中心地砖、北岸陆地 |
| `building` | 35 | 四座组屋楼体、14 个数据中心厅、淡化厂、3 个烟囱、6 栋托管新城高楼、6 栋远景旧组屋、子午大厦 |
| `roof` | 5 | 四座组屋 + 熟食中心的雨水遮挡区域 |
| `collider` | 8 | 海堤栏杆（2）、关卡封堵、法伊兹和单车（2）、围挡南墙、围挡侧墙（2） |
| `prop` | 582 | 其余实体：路灯、长椅、树、围栏、柜子、立柱、摊位的墙 / 柜台 / 灶台、餐桌和圆凳、围挡隔离墩（106）、灯带、塔吊 …… |
| `instanced_prop` | 4 | 车道虚线、海堤栏杆立柱（两段）、灵堂椅子 |
| `scatter` | 1 | 积水坑（26 个） |
| `sign` | 24 | 所有带文字的招牌和屏幕（含 8 个摊位招牌、4 座组屋楼号牌 × 2 面） |
| `figure` | 4 | 老谭、阿姨、法伊兹、夜班食客 |
| `light` | 13 | 点光源（路灯 4、熟食中心 4、组屋 2、关卡 1、围栏 1、灵堂 1） |
| `marker` | 3 | 未被引用的位置常量 |
| `player_spawn` | 1 | 陆遥出生点 |
| `reading_point` | 3 | 终端、电缆柜、浮标接口 |
| `talk_point` | 3 | 老谭、法伊兹、阿姨 |
| `look_point` | 5 | 水温牌、谭记招牌、围挡、灵堂 + 烟囱目标 |
| `robot_spawn` | 5 | 关怀员、配送车、清洁机器人、巡逻四足、站岗四足 |
| `waypoint_path` | 5 | 对应 5 个出生点，共 17 个路点 |

另外：`instances` 里的每个实例没有单独 id；路点也没有单独 id，用所属 `waypoint_path` 的 id 加 `points` 下标引用。

## 5. 模糊之处和没能精确抽取的部分（没有凑数）

1. **积水坑的位置**。26 个积水坑用的是 `TX.rng(7)`，而 `src/textures.js` 不在上传文件里，无法复现随机序列。所以写成一个 `scatter` 条目：数量 26、种子 7、取值范围（x -65..70，z -48..-30，宽 1.5..5，深 1..3.5）、`positions_exact: false`。任务 C 可以自己在这个范围里撒点，或者直接忽略。校验脚本验证的是数量（循环 `i < 26`）。
2. **随机的闪灯周期**。北岸附近 4 个浮标的闪烁周期是 `2.5 + Math.random()`，每次运行都不同。数据里存 2.5，加 `period_jitter_s: 1.0`。
3. **碰撞盒的语义**。`physics.js` 不在上传文件里。我假设 `addMeshCollider(mesh)` 取网格的包围盒，`addBox(x0,y0,z0,x1,y1,z1)` 取显式范围，默认 `climb:true`、`occluder:true`。这个假设用 `godot/layout.json`（Godot 版导出的 181 个碰撞盒）交叉验证过：它看起来是另一个、熟食中心布局更新过的版本（推测），不能直接拿来比总数，但我的 166 个盒子（去重后 160 个）里有 150 个和它逐个相同（含 `climb` / `occluder` 默认值），说明语义没理解错。`godot/layout.json` 不作为输入。
4. **人物和单车**被当作一个条目（`figure`、`faiz_ebike`），身体各部分放在 `parts`（局部坐标）里，没有拆成独立条目。子午大厦的 `THREE.Group` 没有旋转，已展开成世界坐标的 5 个条目。
5. **组屋的窗户贴图**（`TX.windowTexture`）、天空着色器、雾、雨、动态闪灯逻辑不导出；只保留 `blink` / `flicker` 标记，由 UE 侧自己实现。
6. `scatter` 的 `size` 只是散布范围的外框（135 × 18），不是某个形体。
7. 组屋条目里没有窗户行列数、楼层数的独立字段，需要时从 `slab` 的 `size.y`（= 楼层 × 2.9 m）推算；`size.y` 已含架空层之上的部分，楼体底部在 y = 4.4（`pos.y - size.y/2`）。
8. 机器人路点只有 x、z（原型里没有 y），数据里 y 写 0。第三个数是该路点的朝向（`look_yaw_rad`），只有安保四足第一队有。

## 6. 校验脚本做了什么

`python3 -I validate_layout.py [CHORUS_ROOT]`，默认读 `/mnt/user-data/uploads/chorus`。32 项检查，每项打印 PASS / FAIL，任一 FAIL 则退出码为 1。

1. JSON Schema 校验（内置一个小型校验器，不需要 `jsonschema` 包）；`additionalProperties: false`，拼错字段名会报错。
2. id 唯一；`anchor` / `path_ref` / `spawn_ref` 都指向存在的 id。
3. 全部数字有限（`NaN` / `Infinity` 直接判失败）。
4. `meta` 里的各类型计数、总数、碰撞数、路点数、实例数和条目一致。
5. `ch0.json` 的每个读数点（含 `check` 重来点、停留时间、脑温增量）、交谈点（含半径、台词）、查看点、烟囱目标、出生点，在布局里都有 0.01 m 以内的对应条目；`world.js` 的 `POS` 常量也逐个对上。
6. 机器人：5 个出生点和路点与 `main.js` 的 `robots.add(...)` 字面量完全一致（顺序、x、z、朝向）；`ch0.json` 里的路径在循环意义上一致（起点不同时给 WARN，见第 8 节）。
7. **数量对账**（核心）：脚本逐行读取 `world.js` 文本，用正则抓出 `for` 循环头（`for (const x of [...])`、`for (let z = a; z > b; z -= k)`）并自己做循环算术，按每一行创建的对象数推出期望值，再和 JSON 里按 `source` 行号 + 类型统计的数量逐点比对（122 个“行号 × 类型”站点，697 个条目）。每个站点带一个“守卫字符串”，如果 `world.js` 被改过、行号错位，会先报“守卫失败”而不是静默通过。循环算术里需要说明的几处（脚本里都有注释）：
   - 组屋立柱数 `(nx+1)*2`，`nx = max(1, round((w-1.2)/6))`。用的是 JS 的 `Math.round`（0.5 向上），不是 Python 的银行家舍入，因此脚本里写了 `js_round`。
   - 灯带 `for (px = x0+3; px < x1-2; px += 6)` 用浮点累加，和 JS 完全一样。
   - 车道虚线有 `&& di < 60` 的上限，两个循环合计 40（24 + 16），小于上限。
   - 熟食中心灶台是 8 个摊位减去空档的“招租”摊（`!(i === 3 && side > 0)`）= 7。
   - 围挡隔离墩 `for (z = -46; z < 70; z += 2.2)` = 53 个 × 两侧 = 106。
   - 海堤栏杆立柱每段 `ceil(w/2)`：70 + 33 = 103。
   - 碰撞总数 = 没写 `collide:false` 的 `box()` 调用 + `addMeshCollider(slab)` + 8 个 `addBox`，推出 166，和数据里带 `collide` 的条目数一致，也和 mock 实际记录的 166 次碰撞登记一致。
8. 闪烁条目（37）和 `W.blinkers.push` 展开循环后的数量一致；烟囱 3 个且都是 312 °C；闪烁（烛火 2 + 空档招牌 1）。
9. 数据本身的合理性：机器人路点（半径 0.5 m）、重来点和出生点（半径 0.3 m）都不在任何碰撞盒里。

我另外手工对被修改的 JSON 做了反向测试（删一个立柱、挪读数点 0.5 m、写入 Infinity、重复 id、挪动路点、非法 zone），校验脚本全部报 FAIL，退出码非 0。

## 7. 将来怎么用 PCG / 模块化资产替换白盒，而不改 id

- `id` 是契约：永远不重命名、不复用。将来把某个白盒换成正式资产，只改这个条目的 `asset` 字段，其余字段（位置、尺寸、温度、碰撞）保持不变，它们变成“占位体积 / 约束”。
- `asset.mode` 取值：
  - `whitebox`（默认）：用引擎自带基本形状，按 `shape` / `size` 生成。
  - `modular`：`asset.ref` 是静态网格或蓝图路径，按 `pos` / `rot_y` 放置，尺寸用 `size` 和资产包围盒的比值缩放（或者忽略）。
  - `pcg`：`asset.ref` 是 PCG 图 / PCG 体积蓝图。条目的 `pos` + `size` 就是 PCG 体积的范围，例如把 `hdb47.slab` 的 `asset.mode` 改成 `pcg`，由 PCG 生成立面模块。
  - `skip`：不生成（例如 PCG 已经生成了柱子，就把同 zone 里的 `pillar_*` 设为 `skip`）。
- 想增加细节就**新增 id**，不要改旧 id；删掉的条目把 `asset.mode` 设成 `skip` 而不是删行，这样引用它的 `anchor` / 存档不会悬空。
- `zone` + `role` 可作为 PCG 点集或数据层的标签：例如 `hdb*` + `pillar` 是一排架空层柱，PCG 图可以直接用这些条目的 `pos` 作为输入点。
- 重新抽取（`tools/run_extract.sh`）时，同一份源码得到同样的 id；如果 `world.js` 中途增减了同类对象，同 `zone.role` 下的 `_NN` 编号可能顺延，所以替换过的条目建议在 `asset.ref` 里同时写下原 `source`，方便人工对账。

## 8. 给任务 C 的消费方式

1. 读 `nanbu_ch0.json`，先看 `meta.ue_conversion` / `ue_size_and_yaw`，按第 2 节的公式换算：`loc = (-z*100, x*100, y*100)`，`extent = (size.z*100, size.x*100, size.y*100)`，`yaw = 180 - degrees(rot_y)`。`rot_x` / `rot_z` 只有 4 个条目有（输水管 2、子午大厦顶环、炒粿条机器人手臂），按各自情况处理。
2. 按 `type` 分派：
   - `ground` / `building` / `prop` / `sign` / `roof` / `collider` / `sea` / `sky`：用 `/Engine/BasicShapes/Cube`（`shape: box`）、`Plane`、`Cylinder`、`Sphere` 生成，缩放 = `extent / 基本形状尺寸（100 cm）`。`plane` 的 `size.z = 0`，缩放里对应轴取一个很小的厚度。`collider` 生成不可见的阻挡体；`prop` 等带 `collide` 的条目开启碰撞，不带的关闭。`roof` 是一个 `rect`，生成一个雨水遮挡体积（不渲染）。`sky` / `sea` 建议改用引擎自带的天空大气和水体，只取 `pos` / `size` 做参考。
   - `instanced_prop`：用一个 `InstancedStaticMesh` / HISM 组件，逐个 `instances[].pos`、`rot_y` 添加。
   - `scatter`：自行在 `scatter` 范围里撒点，或跳过。
   - `figure`：先用 `parts` 搭一个简易白盒人，之后换成 MetaHuman / 机器人资产。
   - `light`：生成 `PointLight`。`intensity` 是 Three.js 单位，不是 UE 的坎德拉，需要任务 C 自己做经验换算（建议先按 `distance_m` 设衰减半径，再手动调亮度）；`decay: 1.7`。
   - `reading_point` / `talk_point` / `look_point`：生成 `AReadingPoint` / `ATalkPoint` 之类的标记 Actor（球体半径取 `interact_radius_m` / `radius_m`），台词和文本可以导成 DataTable。`anchor` 指向它依附的 Actor。
   - `robot_spawn` + `waypoint_path`：生成出生点 Actor 和路点样条 / 路点 Actor 序列，`loop: cycle` 表示首尾相连循环。`look_yaw_rad` 是到该点时的朝向（弧度，同样需要 `180 - degrees` 的换算）。
   - `marker`、`player_spawn`：按需生成。
3. **文件夹**：`/Game/.../Nanbu/Ch0/<zone>/`（编辑器大纲里的 `Nanbu_Ch0/<zone>`），Actor Label 用 `name`，同时给每个 Actor 加 Tag `nanbu_ch0:<id>`。
4. **可重复运行**：生成前先删掉所有带 Tag 前缀 `nanbu_ch0:` 的 Actor，再按 JSON 重新生成。因为 `id` 稳定，Tag 也稳定。
5. **替换槽**：先检查 `asset.mode`；非 `whitebox` 时按第 7 节处理。
6. 性能提示：条目共 582 个 `prop`，其中围挡隔离墩 106 个、圆凳 32 个、柱子等重复很多。建议对同一 `zone` 同一 `role` 且同一 `size` 的 `prop` 合并成 HISM。

## 9. 我发现的不一致 / 疑似问题（只列出，没有修改）

1. **关怀员巡逻起点不一致**。`main.js` 的 `robots.add('care', ...)` 起点是 `[-14,4]`（组屋架空层），`ch0.json` 的 `robots.spawns` 同一条路径起点是 `[4,-20]`（熟食中心）。两者是同一个循环、只是起点不同（脚本验证过循环等价），机器人出生在第一个路点，所以实际出生位置不同。布局数据按运行中的原型（`main.js`）。
2. **烟囱目标数量**。`world.js` 有 3 个烟囱（x = -275、-250、-225），`ch0.json` 的 `stack.targets` 只列了两个（-275、-250），AGENTS 5.8 写的是“任一烟囱”。第三个（-225）是否有效取决于 `story.js` 的实现，数据里 `targets` 只带了两个，`north_shore.stack_02` 没有列入。另外 `targets` 的 y = 40，而烟囱中心 y = 39、顶高 78。
3. **`ch0.json` 的 `_doc` 引用了 AGENTS.md “第 10 节”的步骤格式**，但 AGENTS.md 只到第 9 节，没有第 10 节。
4. **摊位隔板重叠**（`world.js:279`）。每个摊位在 `zc ± 1.8` 各放一块隔板，而相邻摊位间距正好是 3.6，所以相邻摊位共用同一个 z：每侧 4 个摊位本应 5 块隔板，实际放了 8 块，其中 3 对完全重合（两侧共 6 对）。16 条目中只有 10 个不同位置：会有重合面闪烁，以及重复的碰撞盒（交叉验证里我的 166 个盒子只有 160 个不重复，差的正是这 6 个）。数据里保留了 16 个（`hawker.stall_<w|e><0-3>_partition_<south|north>`），任务 C 可以去重。
5. **读数点位置高度**。`POS.buoyPort` = (-28, 1.15, -49.4)：这个点在浮标接口机体上方 0.05 m、屏幕平面（z = -49.27）后方 0.13 m，x、z 在机体范围内；终端和电缆柜的读数点则在设备外表面前方 0.1–0.25 m。因为互动距离 2 m，实际游玩没问题，但三个点的取法不统一。
6. **“07 号浮标”的歧义**。浮标数据接口屏幕写“公共数据接口 · 07”，AGENTS 5.1 说 7 号浮标距北岸排放口 180 m；而游戏里能看见的、离海堤最近的浮标（-28, -78）离排放口约 1.1 km。我没有把它叫做“07 号浮标”（id 是 `seawall.buoy_local_float`），避免给人误导。
7. **三个未使用的位置常量**：`POS.plant`（-250, 60, -1200）、`POS.westDC`、`POS.eastDC` 在上传的 `story.js` / `main.js` 里都没被引用（其他模块如 `hud.js` 没上传，不排除被用到）。`POS.plant` 的 y = 60、z = -1200 也和烟囱位置（y = 39，z = -1205）对不上。已导出为 `marker`。
8. **热读温度表和 AGENTS 5.4 的差异**（不是 bug，供文档补充）：AGENTS 只写了“北岸数据中心 41”，`world.js` 里长庚系数据中心是 39；灶台发光块是 90；堤道灯头是 50（路灯灯头 55）；衣服 31–32、手臂 32；步道铺装 30.5；人行道 30。
9. **同一份数据有两处来源**。读数 / 交谈 / 查看数据同时写在 `story.js` 和 `ch0.json` 里（围挡的区段字段名分别是 `seg` 和 `seg_x`，值相同）。目前两处数值一致，但将来改一处容易漏另一处。本布局数据以 `ch0.json` 为准（位置已经和 `world.js` 的 `POS` 互相验证）。
10. 小事：西侧围栏在 z -47.6..-46 留了 1.6 m 的缺口（推测是入口）；电缆桥架（x 44.05..49.55，z -49.8）从围栏西侧墙段（z -50..-47.6）中间穿过，桥架无碰撞，不影响通行，但视觉上穿墙。关卡横梁（14 × 1.6 m）没有登记进 `W.roofs`，雨会从下方漏过，影响很小。

## 10. 重新生成和校验

```bash
cd /home/claude/out/layout
tools/run_extract.sh /mnt/user-data/uploads/chorus /home/claude/out/layout   # 需要 node + python3
python3 -I validate_layout.py                                                 # 32/32 PASS
```

没有联网、没有装包、没有启动浏览器。

在你的 Mac 上（这个文件夹放在 `~/Code/chorus/design-v2/layout/`）：

```bash
cd ~/Code/chorus/design-v2/layout
python3 validate_layout.py ~/Code/chorus        # 参数是仓库根目录，里面要有 src/ 和 godot/story/ch0.json
tools/run_extract.sh ~/Code/chorus .            # 重新抽取，需要 node 和 python3；会覆盖本目录的 nanbu_ch0.json
```

校验脚本会核对 `world.js` 的行号，所以改过 `src/world.js` 以后要先重新抽取，再校验。
