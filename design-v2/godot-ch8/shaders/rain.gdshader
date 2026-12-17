shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec3 pos;
void vertex(){
	VERTEX.x -= VERTEX.y * 0.075;
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment(){
	ALBEDO = vec3(0.55, 0.72, 0.8);
	ALPHA = 0.16 * smoothstep(0.4, 2.4, length(VERTEX));
}
