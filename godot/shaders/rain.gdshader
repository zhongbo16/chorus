shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec3 pos;
void vertex(){
    VERTEX.x -= VERTEX.y*0.075;
    pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    vec2 p=pos.xz;
    bool west=p.x>-52.0 && p.x< -8.0 && ((p.y>-1.0 && p.y<11.0)||(p.y>39.0 && p.y<51.0));
    bool east=p.x>26.0 && p.x<64.0 && ((p.y>-14.0 && p.y< -2.0)||(p.y>34.0 && p.y<46.0));
    bool market=p.x>-2.5 && p.x<10.5 && p.y> -22.5 && p.y< -5.5;
    if(pos.y<0.0 || west || east || (market && pos.y<5.2)) discard;
    ALBEDO=vec3(0.53,0.72,0.94);
    ALPHA=0.17*smoothstep(0.4,2.4,length(VERTEX));
}
