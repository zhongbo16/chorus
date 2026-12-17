// 热读 material (from the author's Chapter 0): each mesh shows its own temperature (instance uniform `temp`,
// °C) on an ironbow ramp. The span (t_min..t_max) is switched by the mouse wheel: narrow / mid / wide.
shader_type spatial;
render_mode unshaded, cull_disabled;

instance uniform float temp = 29.0;
global uniform float thermal_min;
global uniform float thermal_max;
varying vec3 wpos;

vec3 ironbow(float x) {
	vec3 c0 = vec3(0.0, 0.0, 0.02);
	vec3 c1 = vec3(0.12, 0.0, 0.38);
	vec3 c2 = vec3(0.55, 0.02, 0.55);
	vec3 c3 = vec3(0.9, 0.18, 0.12);
	vec3 c4 = vec3(1.0, 0.58, 0.0);
	vec3 c5 = vec3(1.0, 0.9, 0.35);
	vec3 c6 = vec3(1.0, 1.0, 0.96);
	if (x < 0.15) return mix(c0, c1, x / 0.15);
	if (x < 0.35) return mix(c1, c2, (x - 0.15) / 0.2);
	if (x < 0.55) return mix(c2, c3, (x - 0.35) / 0.2);
	if (x < 0.75) return mix(c3, c4, (x - 0.55) / 0.2);
	if (x < 0.9) return mix(c4, c5, (x - 0.75) / 0.15);
	return mix(c5, c6, (x - 0.9) / 0.1);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 cell = floor(wpos * 3.0);
	float n = fract(sin(dot(cell.xz + cell.y * 7.13, vec2(12.9898, 78.233))) * 43758.5453);
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float span = max(1.0, thermal_max - thermal_min);
	float k = span / 36.0;   // noise and facing scale with the span so the narrow span is not all noise
	float t = temp + (n - 0.5) * 0.35 * min(k, 1.0) + (facing - 0.5) * 0.9 * min(k, 1.0);
	ALBEDO = ironbow(clamp((t - thermal_min) / span, 0.0, 1.0));
}
