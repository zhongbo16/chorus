import * as T from 'three';
import maps from './maps.js';
export function finish(scene){
 const cache=new Map();
 for(const o of scene.children){
  const key=o.material?.name;
  if(!Object.hasOwn(maps,key))continue;
  if(!cache.has(key)){
   const [map,normalMap,roughnessMap]=maps[key].map((data,i)=>{
    const t=typeof Image==='undefined'?new T.Texture():new T.TextureLoader().load(data);
    if(!i)t.colorSpace=T.SRGBColorSpace;
    t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=4;return t;
   });
   cache.set(key,{map,normalMap,roughnessMap,bumpMap:null});
  }
  const m=o.material;
  Object.assign(m,cache.get(key));
  m.color.set({road:0xb9c5d3,cement:0x9b9faa,jade:0xe0e3df,steel:0xb9c4ce}[key]);
  m.roughness={road:.86,jade:.85,steel:.93,cement:1}[key];
  m.metalness=key==='steel'?.65:0;
  const g=o.geometry,{width:w,height:h,depth:d}=g.parameters;
  const {uv,normal}=g.attributes,scale={road:2.7,cement:3.4,jade:1.55,steel:1.2}[key];
  for(let j=0;j<uv.count;j++){
   const u=Math.abs(normal.getX(j))>.9?d:w,v=Math.abs(normal.getY(j))>.9?d:h;
   uv.setXY(j,uv.getX(j)*u/scale,uv.getY(j)*v/scale);
  }
 }
}
