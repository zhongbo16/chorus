// Black moving water: low swell, rain-pocked micro normals, sharp highlights so lamps streak on it.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 deep : source_color = vec3(0.006, 0.011, 0.016);
uniform vec3 shallow : source_color = vec3(0.01, 0.025, 0.03);
uniform float swell = 0.22;
uniform vec4 cuts[16];          // x0, x1, z0, z1: land and basements where the sea must not show (layout meta.sea_cuts)
uniform int n_cuts = 0;
varying vec3 wp;

float hash(vec2 v) { vec3 p = fract(vec3(v.xyx) * 0.1031); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float waves(vec2 p, float t) {
	return sin(p.x * 0.09 + p.y * 0.05 + t * 0.45) * 0.8 + sin(p.x * 0.21 + t * 0.7) * 0.4 + sin(p.y * 0.17 - t * 0.55 + p.x * 0.05) * 0.6
		+ sin((p.x + p.y) * 0.43 + t * 1.3) * 0.18 + sin((p.x - p.y) * 0.71 - t * 1.7) * 0.09;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(wp.xz, TIME) * swell;
	wp.y += waves(wp.xz, TIME) * swell;
}
void fragment() {
	for (int i = 0; i < n_cuts; i++) {
		vec4 c = cuts[i];
		if (wp.x > c.x && wp.x < c.y && wp.z > c.z && wp.z < c.w) {
			discard;
		}
	}
	vec2 p = wp.xz;
	float e = 0.15;
	float h0 = waves(p, TIME);
	vec2 g = vec2(waves(p + vec2(e, 0.0), TIME) - h0, waves(p + vec2(0.0, e), TIME) - h0) / e * swell;
	// chop and rain rings
	vec2 c = vec2(vnoise(p * 1.7 + TIME * 0.4) - vnoise(p * 1.7 - vec2(3.1, 1.3) - TIME * 0.35),
	              vnoise(p * 1.9 + vec2(5.2, 2.0) - TIME * 0.45) - vnoise(p * 1.9 + TIME * 0.3));
	vec2 st = p * 3.0;
	vec2 cell = floor(st);
	vec2 v = fract(st) - 0.5 - (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.5;
	float tt = fract(TIME * 1.3 + hash(cell + 3.0));
	float d = length(v) - tt * 0.45;
	float ring = cos(60.0 * d) * exp(-abs(d) * 30.0) * (1.0 - tt);
	vec3 n = normalize(vec3(-g.x - c.x * 0.35 + v.x * ring * 0.5, 1.0, -g.y - c.y * 0.35 + v.y * ring * 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep, shallow, fres * 0.6);
	ROUGHNESS = 0.06 + 0.06 * vnoise(p * 0.3);
	METALLIC = 0.0;
	SPECULAR = 0.75;
}
