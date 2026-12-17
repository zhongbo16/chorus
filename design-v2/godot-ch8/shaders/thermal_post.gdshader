// 热读 lens overlay: scanlines, sensor noise, vignette.
shader_type canvas_item;

void fragment() {
	vec2 uv = SCREEN_UV;
	float scan = 0.5 + 0.5 * sin(uv.y * 820.0 + TIME * 30.0);
	float n = fract(sin(dot(uv * vec2(1234.5, 987.6) + fract(TIME * 7.0), vec2(12.9898, 78.233))) * 43758.5453);
	float vig = smoothstep(0.35, 0.95, distance(uv, vec2(0.5)) * 1.25);
	COLOR = vec4(vec3(0.0), clamp(scan * 0.09 + n * 0.06 + vig * 0.75, 0.0, 1.0));
}
