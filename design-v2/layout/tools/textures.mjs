export function rng(seed) { let s = seed >>> 0 || 1; return () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; }; } // NOT the project's rng (textures.js not provided)
export const screenTexture = (lines, o = {}) => ({ tex: 'screen', lines: lines.map(l => l.t), opts: o });
export const neonSign = (t, o = {}) => ({ tex: 'neon', text: t, sub: o.sub || null });
export const paintedText = t => ({ tex: 'painted', text: t });
export const posterTexture = o => ({ tex: 'poster', text: o.title, sub: o.sub, foot: o.foot, repeat: { set() {} } });
export const windowTexture = o => ({ tex: 'window', o });
export const newtownTexture = o => ({ tex: 'newtown', o });
