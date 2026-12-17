// Final touch over the 3D image: a light vignette and very fine film grain. No colour tricks.
shader_type canvas_item;
uniform float vignette = 0.32;
uniform float grain = 0.035;
void fragment() {
	vec2 uv = SCREEN_UV;
	float d = distance(uv, vec2(0.5));
	float v = smoothstep(0.45, 0.95, d) * vignette;
	float n = fract(sin(dot(uv * vec2(1931.7, 873.1) + fract(TIME * 13.0) * 17.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	// darken toward the edges; grain is mid-grey noise blended at low alpha
	COLOR = vec4(vec3(0.5 + n), grain);
	COLOR = mix(COLOR, vec4(0.0, 0.0, 0.0, 1.0), v);
	COLOR.a = max(COLOR.a, v);
}
