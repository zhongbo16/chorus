export const log = [];
const L0 = () => { const o = {}; Error.captureStackTrace(o); const out = []; for (const l of o.stack.split('\n')) { const m = l.match(/at (?:(\S+) \()?file:\/\/\/.*\/world\.js:(\d+):\d+/); if (!m) continue; const fn = m[1] || '<anon>'; if (['add','box','plane','flat','point'].includes(fn)) continue; out.push([fn, +m[2]]); } return out; };
const L = L0;
export function addBox(x0, y0, z0, x1, y1, z1, o = {}) { log.push({ kind: 'addBox', min: [x0, y0, z0], max: [x1, y1, z1], opts: o, line: L() }); }
export function addMeshCollider(m, o = {}) { log.push({ kind: 'meshCollider', mesh: m, opts: o, line: L() }); }
