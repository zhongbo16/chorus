import * as T from 'three';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';
export function meal(){
 const root=new T.Group(),parts=new Map();root.name='TanKee';
 function part(color,g,x=0,y=0,z=0,rx=0,ry=0,rz=0){
  g.rotateX(rx).rotateY(ry).rotateZ(rz).translate(x,y,z);
  if(!parts.has(color))parts.set(color,[]);
  parts.get(color).push(g.index?g.toNonIndexed():g);
 }
 const pi=Math.PI,ivory=0xffefca,jade=0x1d635c;
 part(ivory,new T.LatheGeometry([[0,.006],[.047,.006],[.047,0],[.052,0],[.052,.009],[.073,.021],[.094,.048],[.113,.092],[.113,.096],[.109,.097],[.091,.053],[.069,.027],[.045,.016],[0,.016]].map(p=>new T.Vector2(...p)),64));
 for(const [r,y] of [[.113,.095],[.11,.085],[.108,.08],[.051,.004]])part(jade,new T.TorusGeometry(r,.0015,8,64),0,y,0,pi/2);
 part(0x9c4519,new T.CylinderGeometry(.1,.085,.025,48),0,.062,0);
 for(let i=0;i<23;i++){
  const pts=Array.from({length:22},(_,k)=>{
   const a=k*.42+i*.68,r=.042+.022*Math.sin(i*1.7+k*.13)+.009*Math.cos(a*3);
   return new T.Vector3(r*Math.cos(a),.078+.004*Math.cos(a*4+i)+.00052*i,r*Math.sin(a));
  });
  part(0xeeb349,new T.TubeGeometry(new T.CatmullRomCurve3(pts),52,.002,5));
 }
 for(let i=0;i<4;i++){
  const a=i*.48;
  part(0xb34024,new T.SphereGeometry(1,18,10).scale(.034,.008,.016),.061*Math.cos(a),.094+i*.002,.061*Math.sin(a),.24,-a);
 }
 for(let i=0;i<22;i++){
  part(i%3?0x529538:0xaaca51,new T.TorusGeometry(.004,.0013,5,10),.043*Math.cos(i*7),.098,.043*Math.sin(i*4),i*.5,i);
 }
 for(let x of [.143,.157])part(0xbf7637,new T.CylinderGeometry(.004,.002, .249,12),x,.005,0,pi/2,.08);
 for(const [color,arr] of parts){
  const m=new T.Mesh(mergeGeometries(arr),new T.MeshStandardMaterial({color,roughness:.32}));
  m.name='TanKee_'+color.toString(16);m.userData.temp=color===ivory?42:color===0xbf7637?30:52;
  m.castShadow=m.receiveShadow=true;root.add(m);
 }
 return root;
}
export function serve(scene){
 const model=meal();
 for(const [x,y,z,r] of [[2.36,.841,-18.29,0],[1.88,.841,-15.21,3.14],[6.14,.841,-11.5,3.14],[-.33,1.148,-19.43,1.57]]){
  const plate=model.clone();plate.position.set(x,y,z);plate.rotation.y=r;scene.add(plate);
 }
}
