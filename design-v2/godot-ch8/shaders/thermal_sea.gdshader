// 热读 for the sea: 30.2 °C everywhere except the warm tongue from the outfall (+8 °C at the mouth, fading).
// Same function as thermal.gd sea_temp(); plume parameters come from layout.json meta.plume.
shader_type spatial;
render_mode unshaded, cull_disabled;

global uniform float thermal_min;
global uniform float thermal_max;
uniform vec2 p0 = vec2(10.0, -200.0);
uniform vec2 dir = vec2(0.24, -0.97);
uniform float len = 70.0;
uniform float w0 = 3.0;
uniform float w1 = 22.0;
uniform float dt = 8.0;
uniform float base_t = 30.2;
varying vec3 wpos;

float sea_temp(vec2 p) {
	vec2 d = normalize(dir);   // the plume runs out to sea (south, +z) from the mouth
	float s_raw = dot(p - p0, d) / len;
	float s = clamp(s_raw, 0.0, 1.0);
	vec2 c = p0 + d * s * len;
	float w = mix(w0, w1, s);
	float warm = dt * exp(-2.2 * s) * exp(-pow(length(p - c) / w, 2.0));
	if (s_raw < 0.0) warm *= exp(s_raw * 40.0);
	return base_t + warm;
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
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float ripple = sin(wpos.x * 0.35 + TIME * 0.6) * sin(wpos.z * 0.27 - TIME * 0.4) * 0.12;
	float span = max(1.0, thermal_max - thermal_min);
	ALBEDO = ironbow(clamp((sea_temp(wpos.xz) + ripple - thermal_min) / span, 0.0, 1.0));
}
