// Machine coral: wet, dark, grown. v9 is fine and dark teal with faint growth seams; v7 is grey-white,
// chalky and pitted (barnacles are separate instances). Triplanar world noise so instances never repeat.
shader_type spatial;

uniform vec3 base : source_color = vec3(0.06, 0.085, 0.09);
uniform vec3 tip : source_color = vec3(0.10, 0.16, 0.17);
uniform vec3 seam : source_color = vec3(0.2, 0.85, 0.95);
uniform float seam_glow = 0.35;
uniform float chalk = 0.0;
uniform float wet = 0.8;
uniform vec3 sheen : source_color = vec3(0.10, 0.16, 0.19);   // the sky and sea in a wet surface
varying vec3 wp;
varying vec3 wn;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n1 = vn(wp * 3.1);
	float n2 = vn(wp * 11.0);
	float n3 = vn(wp * 0.7);
	float up = clamp(wn.y, 0.0, 1.0);
	vec3 col = mix(base, tip, smoothstep(-1.5, 0.4, wp.y) * 0.8 + n3 * 0.3);
	col *= 0.75 + 0.5 * n1;
	// chalky v7 crust
	vec3 crust = vec3(0.42, 0.42, 0.39) * (0.7 + 0.4 * n2);
	col = mix(col, crust, chalk * smoothstep(0.25, 0.6, n1 * 0.6 + n2 * 0.5));
	// below the waterline: slick and black
	float sub = smoothstep(0.0, -0.6, wp.y);
	col *= mix(1.0, 0.35, sub);
	ALBEDO = col;
	float w = wet * (0.6 + 0.4 * up) * (1.0 - chalk * 0.6);
	ROUGHNESS = mix(0.75, 0.12, w) + n2 * 0.12;
	SPECULAR = 0.6;
	// growth seams: thin rings along the branch, very faint, so the lamps stay the only real light
	// thin veins along the branches only (never on the walking surfaces), like a circuit grown in stone
	float side = 1.0 - smoothstep(0.35, 0.6, abs(wn.y));
	float ring = smoothstep(0.97, 1.0, sin(wp.y * 6.0 + n1 * 3.0) * 0.5 + 0.5);
	float vein = smoothstep(0.93, 1.0, sin((wp.x + wp.z) * 5.0 + wp.y * 2.0 + n1 * 4.0) * 0.5 + 0.5);
	EMISSION = seam * seam_glow * max(ring, vein * 0.5) * side * (1.0 - chalk) * (1.0 - sub * 0.7);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// a faint wet sheen so tread edges read at walking distance even on the dark sides
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION += sheen * fres * (0.35 + 0.65 * up) * (1.0 - sub) * mix(1.0, 0.6, chalk);
	RIM = 0.35 * rim;
	RIM_TINT = 0.6;
}
