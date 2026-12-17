// Eye-level tour positions, in world metres. All use the normal walking controller.
export const shots=[
 ['谭记面档',3.95,.1,-17.12,-.28,1.92,-19.88],
 ['东堤组屋',-6,0,-20,-26,9,-.9],
 ['雨夜街口',-6,0,-4,1,2.8,-8],
 ['熟食中心',5,0,-32,3.8,2.65,-19],
 ['北岸海峡',-29,0,-48,-250,39,-1205]
];
export function visit(player,i){
 const [name,x,y,z,tx,ty,tz]=shots[i];
 player.spawn(x,y,z,Math.atan2(x-tx,z-tz));
 player.pitch=Math.atan2(ty-y-1.62,Math.hypot(x-tx,z-tz));player.syncCamera(0);
 return name;
}
