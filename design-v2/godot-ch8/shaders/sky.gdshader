// Night without a moon: near-black zenith, a low haze band on the horizon lit faintly by the town behind her
// (south, cold) and by the plant ahead (north, sodium). No stars through the rain.
shader_type sky;
uniform vec3 zenith : source_color = vec3(0.002, 0.003, 0.005);
uniform vec3 haze : source_color = vec3(0.045, 0.065, 0.08);
uniform vec3 plant : source_color = vec3(0.09, 0.035, 0.012);
uniform float plant_w = 0.35;
void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, -1.0, 1.0);
	float band = exp(-abs(h) * 14.0);
	vec3 c = mix(zenith, haze, band);
	// the plant glow sits low in the north (-z)
	float north = max(0.0, -d.z) * exp(-max(h, 0.0) * 9.0) * exp(-pow(d.x / plant_w, 2.0));
	c += plant * north;
	if (h < 0.0) c = mix(c, haze * 0.4, clamp(-h * 6.0, 0.0, 1.0));
	COLOR = c;
}
