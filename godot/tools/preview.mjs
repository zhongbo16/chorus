import * as T from 'three';
import {createRequire} from 'node:module';
import fs from 'node:fs';
const sharp=createRequire(import.meta.url)('sharp');
const b=fs.readFileSync('art/east_quay.glb'),n=b.readUInt32LE(12),d=JSON.parse(b.subarray(20,20+n)),bin=b.subarray(28+n);
function acc(id){
 const a=d.accessors[id],v=d.bufferViews[a.bufferView],offset=bin.byteOffset+(v.byteOffset||0)+(a.byteOffset||0);
 return new ({5126:Float32Array,5125:Uint32Array,5123:Uint16Array,5121:Uint8Array}[a.componentType])(bin.buffer,offset,a.count*({VEC3:3,VEC2:2,VEC4:4,SCALAR:1}[a.type]));
}
let f=fs.openSync('tools/geos','w'),w=a=>fs.writeSync(f,Buffer.from(new Float32Array(a).buffer));
w([d.images.length]);
for(const img of d.images){
 let v=d.bufferViews[img.bufferView],m=await sharp(bin.subarray(v.byteOffset,v.byteOffset+v.byteLength)).ensureAlpha().raw().toBuffer({resolveWithObject:true});
 w([m.info.width,m.info.height]);fs.writeSync(f,m.data)
}
const layout=JSON.parse(fs.readFileSync('layout.json'));
w([layout.lights.length]);layout.lights.forEach(w);
w([d.materials.length]);
for(let m of d.materials){
 let p=m.pbrMetallicRoughness;
 w([...(p.baseColorFactor||[1,1,1,1]),...(m.emissiveFactor||[0,0,0]),m.extensions?.KHR_materials_emissive_strength?.emissiveStrength||1,p.baseColorTexture?d.textures[p.baseColorTexture.index].source:-1,m.emissiveTexture?d.textures[m.emissiveTexture.index].source:-1,p.roughnessFactor??1])
}
let v=new T.Vector3(),M=new T.Matrix4();
for(let o of d.nodes){
 if(o.mesh==null)continue;
 M.identity();if(o.matrix)M.fromArray(o.matrix);
 for(let p of d.meshes[o.mesh].primitives){
  const a=p.attributes,P=acc(a.POSITION),U=a.TEXCOORD_0!=null?acc(a.TEXCOORD_0):null,C=a.COLOR_0!=null?acc(a.COLOR_0):null,I=p.indices!=null?acc(p.indices):null;
  let q=[];
  for(let i=0;i<(I?I.length:P.length/3);i++){
   let j=I?I[i]:i;
   v.fromArray(P,j*3).applyMatrix4(M);
   q.push(v.x,v.y,v.z,U?U[2*j]:0,U?U[2*j+1]:0,...C?C.subarray(3*j,3*j+3):[1,1,1]);
   if(i%3===2)q.push(p.material);
  }w(q)
 }
}
fs.closeSync(f);
