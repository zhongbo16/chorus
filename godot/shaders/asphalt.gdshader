shader_type spatial;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
float hash(vec2 v) {
 vec3 p=fract(vec3(v.xyx)*0.1031);
 p+=dot(p,p.yzx+33.33);
 return fract((p.x+p.y)*p.z);
}
float noise_field(vec2 p){
 vec2 i=floor(p), f=fract(p);
 f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
 vec2 p=wp.xz;
 float wet=smoothstep(0.33,0.71,noise_field(p*0.49)+0.25*(noise_field(p*3.7)-0.5));
 vec2 st=p*2.6;
 vec2 v=fract(st)-0.5;
 float t=fract(TIME*1.55+hash(floor(st)));
 float d=length(v)-t*0.46;
 float ripple=cos(107.0*d)*exp(-abs(d)*29.0)*(1.0-t)*wet;
 vec3 c=texture(stone,UV).rgb;
 vec3 n=texture(relief,UV).rgb;
 ALBEDO=c*mix(vec3(0.63,0.68,0.72),vec3(0.24,0.29,0.33),wet);
 NORMAL_MAP=vec3(n.xy+ripple*v*0.34,n.z);
 NORMAL_MAP_DEPTH=mix(0.82,0.18,wet);
 ROUGHNESS=mix(0.48,0.065,wet);
 SPECULAR=0.54;
}
