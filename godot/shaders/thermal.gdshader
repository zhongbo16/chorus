// 热读 material: every mesh shows its own temperature (instance uniform `temp`, °C) on an ironbow
// ramp, 24–60 °C (AGENTS.md §5.4). Godot's answer to the UE plan's Custom Primitive Data slot 0.
shader_type spatial;
render_mode unshaded, cull_disabled;

instance uniform float temp = 29.0;
uniform float t_min = 24.0;
uniform float t_max = 60.0;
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

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cell = floor(wpos * 3.0);
	float n = fract(sin(dot(cell.xz + cell.y * 7.13, vec2(12.9898, 78.233))) * 43758.5453);
	// faces turned toward the lens read a touch warmer (emissivity vs. angle), so shapes stay legible
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float t = temp + (n - 0.5) * 0.5 + (facing - 0.5) * 1.4;
	ALBEDO = ironbow(clamp((t - t_min) / (t_max - t_min), 0.0, 1.0));
}
