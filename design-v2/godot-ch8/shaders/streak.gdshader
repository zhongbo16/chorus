// Fake reflection of a light on black water: a vertical card turned toward the camera (around Y only),
// lying from the waterline downward in view, broken by moving ripples. Additive, unfogged near, cheap.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 color : source_color = vec3(0.3, 0.9, 1.0);
uniform float energy = 0.6;
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(vec3(cam.x - o.x, 0.0, cam.z - o.z));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	// the card lies flat on the water and stretches toward the camera
	vec3 wpos = o + right * VERTEX.x * sx + to * (-VERTEX.z) * sz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}
void fragment() {
	float v = UV.y;              // 0 at the light's foot, 1 toward the camera
	float u = abs(UV.x - 0.5) * 2.0;
	float rip = 0.55 + 0.45 * sin(v * 60.0 - TIME * 3.0 + sin(v * 13.0 + TIME) * 2.0);
	float broken = step(0.35, fract(sin(floor(v * 40.0) * 12.9898 + floor(TIME * 4.0)) * 43758.5453));
	float a = (1.0 - u * u) * exp(-v * 2.2) * rip * mix(0.5, 1.0, broken);
	ALBEDO = color * energy * a;
}
