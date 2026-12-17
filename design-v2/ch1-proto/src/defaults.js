// UI wording and engine numbers reused verbatim from the chapter 0 prototype (src/main.js, src/story.js,
// index.html; the same strings are in godot/story/ch0.json "interface" / "robots" / "fail" / "brain").
// ch1.json only supplies interface.forced_read and interface.listen_hint, so everything else falls back here.
// Deliberately NOT carried over: 安's two spoken interface lines ("你刚才断线了。没事吧？" and the
// "下雨天" sync line). They are dialogue, not UI labels, and ch1.json has no version of them.
export const UI = {
  online: '接口：在线 · 安 已连接',
  offline: '接口：已摘下 · 安 听不到你',
  lockout: '接口：安全断开 · 贴片冷却中',
  took_off: '（接口已摘下。安听不到你了。）',
  overheat: '（脑温 +1.00 °C。贴片安全断开，接口被强制摘下。降到 +0.45 °C 以下才能重新戴上。）',
  cooling: '（贴片还在冷却：+%s °C，要降到 +0.45 °C 以下。）',
  rearmed: '（贴片已冷却。按 Q 重新戴上接口。）',
  need_online: '读数需要接口在线 · Q 戴上',
  need_cool: '贴片冷却中 · 不能读数',
  read_hold: '按住 E · 读数：%s',
  read_done: '已读数 · %s',
  talk: 'E · 交谈：%s',
  look: 'E · 查看：%s',
  report: '（%s把你的照片上传到了社区安全频道%s）',
  report_more: '，附近的关怀员正在过来',
  escort_bar: { taxi: '被关怀中 · 车辆到达 %ds · 跑出视线可以甩开', family: '已通知家属 · 到达 %ds · 跑出视线可以甩开' },
  keys: 'Q 摘下/戴上接口 · T 热读 · E 互动 · Shift 跑 · C 蹲 · 空格 跳/攀',
  controls: 'WASD 移动 · 鼠标 看（或方向键）· Shift 跑 · C 蹲 · 空格 跳/攀爬<br>E 互动（按住读数）· T 热读 · Q 摘下/戴上接口 · Esc 暂停',
  paused: '已暂停',
  resume: '点击继续',
};
export const BRAIN = { trip: 1.0, rearm: 0.45, coolOn: 0.035, coolOff: 0.07 };
export const SYNC = { first: 4, every: 12, radius: 30 };
export const fmt = (s, ...a) => { let i = 0; return String(s).replace(/%[sd]/g, () => a[i++] ?? ''); };
