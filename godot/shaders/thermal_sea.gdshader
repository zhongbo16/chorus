// 热读 for the strait: the surface temperature comes from the 北岸 outfall plume (same function as
// seaTemp() in src/world.js). The 南埠 side reads a normal 30.2 °C — which is why the public average looks fine.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float t_min = 24.0;
uniform float t_max = 60.0;
varying vec3 wpos;

float sea_temp(float x, float z) {
	float sx = -250.0, sz = -1165.0, ex = 250.0, ez = -980.0;
	float vx = ex - sx, vz = ez - sz, L2 = vx * vx + vz * vz;
	float s_raw = ((x - sx) * vx + (z - sz) * vz) / L2;
	float s = clamp(s_raw, 0.0, 1.0);
	float cx = sx + vx * s, cz = sz + vz * s;
	float d = length(vec2(x - cx, z - cz));
	float w = 30.0 + 170.0 * s;
	float warm = 8.0 * exp(-1.6 * s) * exp(-pow(d / w, 2.0));
	if (s_raw < 0.0) warm *= exp(s_raw * 12.0);
	return 30.2 + warm;
}

vec3 ironbow(float x) {
	vec3 c0 = vec3(0.0, 0.0, 0.02);
	vec3 c1 = vec3(0.12, 0.0, 0.38);
	vec3 c2 = vec3(0.55, 0.02, 0.55);
	vec3 c3 = vec3(0.9, 0.18, 0.12);
	vec3 c4 = vec3(1.0, 0.58, 0.0);
	vec3 c5 = vec3(1.0, 0.9, 0.35);
	if (x < 0.15) return mix(c0, c1, x / 0.15);
	if (x < 0.35) return mix(c1, c2, (x - 0.15) / 0.2);
	if (x < 0.55) return mix(c2, c3, (x - 0.35) / 0.2);
	if (x < 0.75) return mix(c3, c4, (x - 0.55) / 0.2);
	return mix(c4, c5, clamp((x - 0.75) / 0.15, 0.0, 1.0));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ripple = sin(wpos.x * 0.35 + TIME * 0.6) * sin(wpos.z * 0.27 - TIME * 0.4) * 0.25;
	ALBEDO = ironbow(clamp((sea_temp(wpos.x, wpos.z) + ripple - t_min) / (t_max - t_min), 0.0, 1.0));
}
