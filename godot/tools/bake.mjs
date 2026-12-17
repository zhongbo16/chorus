import {detail} from "./market.mjs";
import * as T from 'three';
import {GLTFExporter} from 'three/addons/exporters/GLTFExporter.js';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';
import {createRequire} from 'node:module';
import {writeFileSync} from 'node:fs';
import {buildWorld} from './source/src/world.js';
import {lighting,dress} from './source/src/quay.js';
import {finish} from './source/src/pbr.js';
import {serve} from './source/src/meal.js';
import {colliders} from './source/src/physics.js';
import {shots} from './source/src/shots.js';
const {createCanvas,loadImage}=createRequire(import.meta.url)('@napi-rs/canvas');
globalThis.ImageData=createRequire(import.meta.url)("@napi-rs/canvas").ImageData;
globalThis.HTMLCanvasElement=createCanvas(1,1).constructor;
Object.defineProperty(HTMLCanvasElement.prototype,"data",{value:undefined});
globalThis.document={createElement:()=>{
 let c=createCanvas(1,1);
 c.toBlob=(cb,type)=>cb(new Blob([c.toBuffer('image/png')],{type:'image/png'}));return c;
}};
globalThis.FileReader=class{readAsArrayBuffer(b){b.arrayBuffer().then(r=>{this.result=r;this.onloadend?.()})}};
const scene=new T.Scene(),world=buildWorld(scene);
lighting(scene,{shadowMap:{}});finish(scene);serve(scene);dress(scene).update(1,false,false);
detail(scene,colliders); shots[3]=["熟食中心",-4.7,0,-27.4,2,3.3,-17]; scene.updateMatrixWorld();
const out=new T.Group(),lights=[],batches=new Map(),textures={},cache=new Map();
for(const k of ['road','cement','jade','steel']){
 textures[k]={};
 for(const [slot,suffix] of Object.entries({map:'BaseColor',normalMap:'NormalGL',roughnessMap:'Roughness'})){
  const pic=await loadImage('tools/source/assets/'+k+'_'+suffix+'.jpg');
  const c=createCanvas(pic.width,pic.height);c.getContext('2d').drawImage(pic,0,0);textures[k][slot]=c;
 }
}
function convert(m){
 if(cache.has(m))return cache.get(m);
 let s=m;
 if(m.isMeshBasicMaterial){
   const col=m.color.clone(),power=Math.max(col.r,col.g,col.b,1);
   s=new T.MeshStandardMaterial({color:0,emissive:col.multiplyScalar(1/power),emissiveMap:m.map,emissiveIntensity:power*1.55,side:m.side,transparent:m.transparent,opacity:m.opacity});
   if(m.transparent)s.map=m.map;
 }
 if(textures[m.name])for(const k in textures[m.name])s[k].image=textures[m.name][k];
 if(s.map&&!s.normalMap&&s.map.image.width===512&&s.bumpMap)s.bumpMap=null;
 if(m===world.sea.material)s.name='Strait';
 cache.set(m,s);return s;
}
const motion=[],joints=new Map();
for(const obj of scene.children){
 if(obj.userData.perform){
   for(const group of obj.children.filter(c=>c.isGroup))joints.set(group,group.children.length>5?'head':'ladle')
 }else if(obj.isGroup&&obj.children.length===3&&Math.abs(obj.position.y-3.67)<.01)joints.set(obj,'fan');
}
for(const [group,type] of joints){
 const j={type,pivot:group.getWorldPosition(new T.Vector3()).toArray(),names:[]};motion.push(j);group.userData.joint=j;
}
scene.traverseVisible(o=>{
 if(o.isPointLight){lights.push([...o.position.toArray(),...o.color.toArray(),o.intensity,o.distance]);return}
 if(!o.isMesh||o.userData.noThermal||o.material.isShaderMaterial)return;
 if(o.isInstancedMesh){
  const m=new T.Matrix4(),col=new T.Color();
  for(let i=0;i<o.count;i++){
   o.getMatrixAt(i,m);m.premultiply(o.matrixWorld);
   if(o.instanceColor)o.getColorAt(i,col);else col.setRGB(1,1,1);
   const id=o.material.uuid+'_'+(o.material.isMeshBasicMaterial?col.getHexString():'')+'_'+Math.floor(m.elements[12]/24)+'_'+Math.floor(m.elements[14]/24)+'_'+o.geometry.uuid;
   if(!batches.has(id)){
    const mat=convert(o.material).clone();
    if(o.material.isMeshBasicMaterial)mat.emissive.multiply(col);else mat.vertexColors=true;
    batches.set(id,{mat,geo:[]});
   }
   const g=o.geometry.clone().applyMatrix4(m);
   if(!o.material.isMeshBasicMaterial){
    const c=new Float32Array(g.attributes.position.count*3);
    for(let j=0;j<c.length;j+=3)col.toArray(c,j);
    g.setAttribute('color',new T.BufferAttribute(c,3));
   }
   batches.get(id).geo.push(g);
  }
 }else{
  const mesh=new T.Mesh(o.geometry,Array.isArray(o.material)?o.material.map(convert):convert(o.material));
  mesh.applyMatrix4(o.matrixWorld);mesh.name='Q'+out.children.length;out.add(mesh);o.parent.userData.joint?.names.push(mesh.name);
 }
});
for(const {mat,geo} of batches.values())out.add(new T.Mesh(mergeGeometries(geo),mat));
const glb=await new GLTFExporter().parseAsync(out,{binary:true,maxTextureSize:1024});
writeFileSync('art/east_quay.glb',new Uint8Array(glb));
writeFileSync('layout.json',JSON.stringify({colliders,lights,shots,motion,roofs:world.roofs}));
console.log(out.children.length,lights.length,colliders.length,glb.byteLength);
