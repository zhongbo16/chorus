# 南埠 · 熟食中心第二版

Godot 4.8 标准版，Apple Silicon。这个目录独立于 GodotQuay、网页和 UE 工程。Mac 双击 Play.command，或从 Godot.app 导入 project.godot 等资源导入完成后按 F5。运行无需 Node、.NET、Xcode、Codex。1 看谭记，4 看入口，2 / 3 / 5 为组屋、街口和海峡。鼠标环顾，WASD 移动，左 Shift 跑，空格跳。G 切换画质，F11 全屏，Esc 释放鼠标，单击恢复。H 隐藏操作栏，P 截图到图片文件夹。终端运行 bash Play.command --album 拍五处。

## 当前范围

本次聚焦环境，未移植完整剧情、机器人、热读或任务。art/east_quay.glb 保留 1,073 个网格，layout.json 含 181 个碰撞体和 8 组活动部件映射。quay.gd 按节点名重建枢轴，驱动 4 个人物转头、1 把勺子、3 台风扇，共 85 个网格。人物仍为简化模型，尚未使用骨骼或全身动作。场景共 41 盏局部灯和一盏方向光。灶台添加蒸汽。asphalt.gdshader 将水膜分布、雨纹和粗糙度用于两个路面，精细模式启用屏幕空间反射。沿用前版生成贴图，没有外部扫描数据。

## 改美术

tools/market.mjs 包含盆栽、单车、排水、机电、灯串、订单、瓶罐和碰撞。tools/source 为本版烘焙所需的原始构件和纹理副本。仅重新生成资产时，在解压后的独立副本用 Node 24 运行 npm install --prefix tools，再从项目根目录执行 node tools/bake.mjs。需中文字体。此命令重写 GLB 和 JSON，两个文件必须一起提交。若增减部件，复核 test_route 计数断言。tools/preview.mjs 与 render.cpp 为离线预览工具，可用 node tools/preview.mjs 后编译 C++17（Clang），以 tools/geos 为标准输入，默认输出室内，额外参数 outside 输出室外，均为 1600×900 RGB 原始像素。离线图采用同一 GLB 和独立 CPU 光照、镜面近似，不代表 Godot 实时反射、阴影或帧率。

## 验证与待办

标准版 Godot --headless --import 后运行 Godot --headless --fixed-fps 60 --quit-after 350。以日志 PASS East Quay 为准。测试含资源计数、五处落地和模拟 W 进入店内。受限环境有系统证书、编辑器快照目录和图标读取报错，未阻止离线测试。此前启动图形窗口在 macOS 注册应用时退出，本版未在该环境重复开窗。下步在用户桌面按 1 和 4 实测，优先检查雨夜亮度、SSR、着色器及人手与餐具接触。未测试绕行所有装饰的碰撞，模型变更后要复查。
