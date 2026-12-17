// Generic plant surface: triplanar world-space grime, panel seams, wet floors. One shader, many tints.
shader_type spatial;

uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 tint2 : source_color = vec3(0.35);
uniform float rough = 0.7;
uniform float metal = 0.0;
uniform float wet = 0.0;
uniform float panel = 0.0;          // panel size in metres (0 = none)
uniform float grime = 0.5;
uniform float noise_scale = 1.0;
uniform float calm = 0.0;          // 创造模式's work light: flatten the blotches so the geometry reads
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform vec3 rim_color : source_color = vec3(0.0);
uniform vec3 face_glow : source_color = vec3(0.0);   // very dim light on vertical faces (riser fronts lit by the aisle strips)
uniform vec3 top_glow : source_color = vec3(0.0);    // a slightly lighter top surface   // a faint cold edge so dark masses read against darker space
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
	vec3 q = wp * noise_scale;
	float n1 = vn(q * 0.8);
	float n2 = vn(q * 4.3);
	float n3 = vn(q * 17.0);
	vec3 col = mix(mix(tint, tint2, smoothstep(0.3, 0.7, n1)), mix(tint, tint2, 0.35), calm);
	col *= 0.85 + 0.3 * mix(n2, 0.5, calm);
	// streaks running down walls
	float streak = vn(vec3(wp.x * 3.0, wp.y * 0.15, wp.z * 3.0));
	float vert = 1.0 - abs(wn.y);
	col *= 1.0 - grime * (1.0 - calm) * vert * 0.35 * smoothstep(0.4, 0.9, streak);
	// darker near the floor
	col *= 1.0 - grime * 0.3 * vert * (1.0 - smoothstep(0.6, 2.2, wp.y));
	float seam = 0.0;
	if (panel > 0.0) {
		vec3 a = abs(fract(wp / panel + 0.5) - 0.5) * panel;
		vec3 w = abs(wn);
		float sx = w.x > 0.5 ? min(a.y, a.z) : (w.y > 0.5 ? min(a.x, a.z) : min(a.x, a.y));
		seam = 1.0 - smoothstep(0.006, 0.02, sx);
		col *= 1.0 - seam * 0.45;
	}
	float puddle = wet * (1.0 - calm) * smoothstep(0.45, 0.65, n1 + 0.25 * (n2 - 0.5)) * clamp(wn.y, 0.0, 1.0);
	col *= mix(1.0, 0.45, puddle);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough + (n3 - 0.5) * 0.15, 0.05, puddle), 0.03, 1.0);
	METALLIC = metal;
	SPECULAR = 0.5;
	float vertf = 1.0 - abs(wn.y);
	EMISSION = glow * glow_energy + face_glow * vertf * (0.6 + 0.4 * n2) + top_glow * clamp(wn.y, 0.0, 1.0) + rim_color * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
