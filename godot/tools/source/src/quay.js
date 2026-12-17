import * as T from 'three';
import {Reflector} from 'three/addons/objects/Reflector.js';
import {FONT,rng} from './textures.js';

function paint(w,h,draw){
  const c=document.createElement('canvas');c.width=w;c.height=h;
  draw(c.getContext('2d'),w,h);
  const tex=new T.CanvasTexture(c);tex.colorSpace=T.SRGBColorSpace;tex.anisotropy=4;
  return tex;
}
function wetRoad(scene){
  const base=Reflector.ReflectorShader;
  const shader={...base,uniforms:{...base.uniforms,elapsed:{value:0}},
  vertexShader:'varying vec3 wPos;\n'+base.vertexShader.replace('vUv =','wPos=(modelMatrix*vec4(position,1.)).xyz; vUv ='),
  fragmentShader:`
  varying vec3 wPos;
  varying vec4 vUv;
  uniform sampler2D tDiffuse;
  uniform float elapsed;
  float hash(vec2 p){vec3 p3=fract(vec3(p.xyx)*.1031);p3+=dot(p3,p3.yzx+33.33);return fract((p3.x+p3.y)*p3.z);}
  float noise2d(vec2 p){
    vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
  }
  void main(){
    vec2 p=wPos.xz;
    vec2 cell=p*2.3,local=fract(cell)-.5;
    float t=fract(hash(floor(cell))+elapsed*1.3);
    float ring=sin(92.*(length(local)-t*.4))*exp(-abs(length(local)-t*.4)*34.)*(1.-t);
    float grain=noise2d(p*84.);
    float wet=smoothstep(.33,.74,noise2d(p*.48)+.22*(noise2d(p*4.)-.5));
    vec2 uv=vUv.xy/vUv.w;
    uv+=vec2(.002,.010)*(grain-.5)*(1.5-wet)+ring*local*.034;
    float blur=.0035*(1.3-wet);
    vec3 reflected=texture2D(tDiffuse,uv).rgb*.4;
    for(int i=1;i<4;i++){
      vec2 off=vec2(blur*.22,blur)*float(i);
      reflected+=.1*(texture2D(tDiffuse,uv+off).rgb+texture2D(tDiffuse,uv-off).rgb);
    }
    float edge=pow(1.-abs(normalize(cameraPosition-wPos).y),3.);
    gl_FragColor=vec4(reflected,(.09+.31*wet+.26*edge)*(.73+.27*grain));
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
  }`};
  const floor=new Reflector(new T.PlaneGeometry(88,44),{shader,textureWidth:768,textureHeight:432,multisample:0,clipBias:.0003});
  floor.position.set(-13,.009,-22);floor.rotation.x=-Math.PI/2;
  floor.material.transparent=true;floor.material.depthWrite=false;floor.userData.noThermal=true;
  floor.raycast=()=>{};scene.add(floor);return floor;
}
export function dress(scene){
 const random=rng(2045),pi=Math.PI,batches=new Map(),fans=[],mist=[];
 const geo=[new T.BoxGeometry(),new T.CylinderGeometry(.5,.5,1,16),new T.SphereGeometry(.5,12,8),new T.CylinderGeometry(.5,.32,1,14)];
 const tempObj=new T.Object3D();
 function part(x,y,z,w,h,d,color,temp=30,shape=0,rx=0,ry=0,rz=0,lit=0){
   const id=[temp,shape,lit].join('/');
   if(!batches.has(id))batches.set(id,{temp,shape,lit,items:[]});
   tempObj.position.set(x,y,z);tempObj.scale.set(w,h,d);tempObj.rotation.set(rx,ry,rz);tempObj.updateMatrix();
   batches.get(id).items.push([tempObj.matrix.clone(),new T.Color(color)]);
 }
 function surface(tex,w,h,x,y,z,yaw,bright=1,temp=34){
   const mat=new T.MeshBasicMaterial({map:tex,color:new T.Color().setScalar(bright),side:T.DoubleSide});
   const m=new T.Mesh(new T.PlaneGeometry(w,h),mat);m.position.set(x,y,z);m.rotation.y=yaw;m.userData.temp=temp;scene.add(m);return m;
 }
 function label(x,y,z,yaw,w,h,title,sub,bg,ink,bright=1){
   const tex=paint(1024,Math.round(1024*h/w),(g,W,H)=>{
     g.fillStyle=bg;g.fillRect(0,0,W,H);
     g.strokeStyle=ink;g.lineWidth=4;g.strokeRect(13,13,W-26,H-26);
     g.textAlign='center';g.textBaseline='middle';g.fillStyle=ink;
     g.font='800 '+Math.floor(H*.51)+'px '+FONT;g.fillText(title,W/2,H*.4,W*.89);
     g.font='600 '+Math.floor(H*.146)+'px '+FONT;g.fillText(sub,W/2,H*.79,W*.87);
     g.globalAlpha=.15;g.fillStyle='#1c1411';
     for(let i=0;i<2200;i++)g.fillRect(random()*W,random()*H,2,random()*6);
   });
   return surface(tex,w,h,x,y,z,yaw,bright);
 }
 function light(x,y,z,color,power,radius){
   const l=new T.PointLight(color,power,radius,1.8);l.position.set(x,y,z);scene.add(l);
 }
 const steel=0x75878d,coal=0x233438,ivory=0xd3c8a8,jade=0x32756d,orange=0xdf5729;
 const pool=paint(128,128,g=>{
  const a=g.createRadialGradient(64,64,0,64,64,64);a.addColorStop(0,'white');a.addColorStop(.5,'rgba(255,255,255,.48)');a.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=a;g.fillRect(0,0,128,128);
 });
 function shade(x,y,z,w,d,opacity){
   const m=surface(pool,w,d,x,y,z,0);m.rotation.x=-pi/2;
   m.material.transparent=true;m.material.color.set(0x030807);m.material.depthWrite=false;m.material.opacity=opacity;
   m.userData.noThermal=true;m.raycast=()=>{};mist.push(m);
 }
 // Aisle floor, washable wall tiles, ventilation runs and fans.
 const tile=paint(512,512,(g)=>{
   g.fillStyle='#364541';g.fillRect(0,0,512,512);
   for(let i=0;i<8;i++)for(let j=0;j<8;j++){
    g.fillStyle=(i+j)%2?'#91a29b':'#bac2af';g.fillRect(64*i+1,64*j+1,62,62);
   }
   for(let i=0;i<14000;i++){g.fillStyle='rgba(45,30,21,.13)';g.fillRect(random()*512,random()*512,2,2)}
 });
 tile.wrapS=tile.wrapT=T.RepeatWrapping;tile.repeat.set(5,6.66);
 const floor=new T.Mesh(new T.PlaneGeometry(12,16),new T.MeshStandardMaterial({map:tile,roughness:.34,metalness:.14}));
 floor.position.set(4,.103,-14);floor.rotation.x=-pi/2;floor.userData.temp=30;scene.add(floor);
 for(let x of [-.7,1,4,7,8.7])part(x,4.84,-14,.13,.23,16.8,coal);
 for(let z=-22;z<=-6;z+=2)part(4,4.9,z,12.8,.14,.15,steel);
 for(const x of [.4,7.6]){
  part(x,4.26,-14,.36,.36,16.6,steel,35,1,pi/2);
  for(let z=-22;z<=-6;z+=1.5)part(x,4.26,z,.39,.055,.39,coal,30,1,pi/2);
 }
 for(const z of [-18.7,-13.5,-8.5]){
  part(4,4.28,z,.055,1.3,.055,coal,30,1);part(4,3.64,z,.28,.23,.28,ivory,36,1);
  const f=new T.Group();f.position.set(4,3.67,z);scene.add(f);fans.push(f);
  for(let j=0;j<3;j++){
    const a=j*pi*2/3,m=new T.Mesh(new T.BoxGeometry(1,.035,.17),new T.MeshStandardMaterial({color:0xa9b9b3}));
    m.position.set(.59*Math.cos(a),0,-.59*Math.sin(a));m.rotation.y=a;m.userData.temp=29;f.add(m);
  }
 }
 // Enamel sign, hand-lettered menu, stacked bowls, sauce jars and bamboo steamers.
 for(const side of [-1,1])for(let i=0;i<4;i++){
   const z=-19.8+i*3.6,x=side<0?-.35:8.35,front=x-side*.29;
   part(x,1.12,z,.69,.055,3.4,steel);
   part(front,.60,z,.055,.9,3.36,i%2?jade:0x824431);
   for(let j=-8;j<=8;j++)part(front-side*.032,.60,z+j*.19,.015,.9,.014,coal);
   part(x,2.23,z,.72,.09,3.38,coal);
   part(x-side*.2,2.16,z,.07,.048,2.96,0xffd290,55,0,0,0,0,3);
   part(x,3.46,z,.24,.87,3.48,coal);
   for(let j=0;j<8;j++)part(x-side*.14,3.12+j*.09,z,.095,.041,3.45,steel);
   const yaw=-side*pi/2;
   label(front-side*.055,.62,z,yaw,1.14,.53,'0'+(i+1)+(side<0?' A':' B'),'EAST QUAY   /   南 埠','#183637','#eed59e',.92);
   for(let j=0;j<4;j++){
    const cz=z+1.1-j*.135;
    part(x,1.25,cz,.102,.21,.102,[0xbb3018,0x442c20,0xeac572,0x8f201b][j],32,1);
    part(x,1.39,cz,.049,.088,.049,ivory,32,1);
   }
   for(let j=0;j<6;j++)part(x,1.19+j*.033,z-.98,.225,.09,.225,ivory,32,3);
   part(x,1.25,z-1.37,.25,.2,.25,0xc79453,45,1);
   part(x,1.36,z-1.37,.265,.03,.265,0xf5c988,45,1);
 }
 label(.045,2.56,-19.8,pi/2,3.37,.91,'谭 記　雲 吞 麵','TAN KEE   •   WANTON MEE     /     1987','#9b2819','#ffe9af',1.9);
 label(-.64,1.61,-18.42,pi/2,.79,.8,'雲吞麵','乾 撈   $ 4.50','#f4d591','#712611',.96);
 light(.56,2,-19.9,0xff904c,9,5);
 for(const z of [-21.1,-18.5,-7.1]){
   part(.17,2.96,z,.02,1.93,.02,coal,30,1);
   part(.17,1.94,z,.35,.48,.35,0xff4824,43,2,0,0,0,1.6);
   for(const y of [1.72,2.16])part(.17,y,z,.18,.056,.18,coal,30,1);
   for(let j=-3;j<=3;j++){const w=.35*Math.sqrt(1-(j*.26)**2);part(.17,1.94+j*.062,z,w+.006,.012,w+.006,0xaa2616,38,1)}
 }
 for(const x of [2.1,5.9])for(const z of [-18.6,-14.9,-11.2,-7.6]){
   shade(x,.108,z,2.45,2.45,.77);
   part(x,.919,z,.24,.15,.15,0x902f24);part(x,1,z,.17,.04,.015,ivory);
   part(x+.25,.937,z,.11,.18,.11,jade,30,1);
   for(let j=0;j<9;j++)part(x+.25+random()*.06-.03,1.09,z+random()*.055-.025,.009,.29,.009,0xbc8c5a,30,0,0,0,random()*.24-.12);
   for(const [a,b] of [[.8,0],[-.8,0],[0,.8],[0,-.8]]){
    part(x+a,.553,z+b,.367,.045,.367,jade,30,1);
    part(x+a,.336,z+b,.095,.4,.095,steel,30,1);
   }
 }
 // Broad soup pot under the ladle. Keep the public terminal entrance clear.
 part(-.38,1.16,-19.98,.42,.18,.42,steel,58,1);
 part(-.38,1.256,-19.98,.387,.014,.387,0xb46a2f,76,1);
 for(const z of [-20.22,-19.74])part(-.38,1.22,z,.17,.03,.11,coal,45);
 for(let i=0;i<20;i++){
   const m=new T.Sprite(new T.SpriteMaterial({map:pool,transparent:true,opacity:.11,depthWrite:false,color:0xffeed9}));
   m.raycast=()=>{};m.userData.steam=i;scene.add(m);mist.push(m);
 }
 // Recessed windows and access decks. Structural rhythm is independent of the lights.
 for(const [cx,frontZ,width,floors,block] of [[-30,-1,44,15,47],[45,-14,38,12,50]]){
   const count=block===47?14:12, bay=width/count;
   const wall=scene.children.find(o=>o.isMesh&&o.position.x===cx&&o.geometry.parameters?.width===width&&o.position.y>15);
   if(wall)wall.material[5]=new T.MeshStandardMaterial({color:0x28373e,roughness:1});
   for(let f=0;f<floors;f++){
    const y=4.4+f*2.9,z=frontZ;
    part(cx,y,z-.79,width,.22,1.65,0xb0b4a7);
    part(cx,y+.22,z-1.5,width,.4,.16,f%5===0?jade:0x85918b);
    for(const dy of [.49,.77,1.04])part(cx,y+dy,z-1.53,width,.044,.05,steel);
    for(let j=0;j<count;j++){
      const x=cx-width/2+bay*(j+.5);
      const color=[0xffad65,0xe8d7a9,0xbadcf7,0xffdc92,0xc9ffe9][Math.floor(random()*5)];
      const lit=random()<.34;
      part(x-bay*.49,y+1.47,z-.84,.16,2.86,1.57,j%4===0?0x486968:0x9a9d92);
      part(x,y+.715,z-1.52,.045,.68,.055,steel);
      part(x-.94,y+1.17,z-.06,.83,2.16,.105,random()<.55?jade:0x775041);
      part(x-.65,y+1.11,z-.14,.04,.18,.06,ivory);
      part(x+.49,y+1.5,z-.08,1.58,1.18,.08,lit?color:0x162431,30,0,0,0,0,lit?1.16:.08);
      for(let k=0;k<4;k++)part(x-.31+k*.53,y+1.51,z-.142,.045,1.25,.062,coal);
      part(x+.49,y+1.5,z-.16,1.66,.052,.05,coal);
      part(x+.49,y+.87,z-.18,1.72,.10,.28,0x899188);
      if(random()<.4)part(x+.49,y+1.94,z-.21,1.66,.21+random()*.31,.025,0x7f7560);
      if((j+f)%3===0){
        part(x,y+2.7,z-.89,1.15,.05,.11,0xbbf5ec,48,0,0,0,0,2.4);
        part(x,y+2.77,z-.87,1.24,.08,.21,steel);
      }
      if(random()<.24){
        part(x+.62,y+.47,z-1.79,.85,.58,.44,0xc6c1ad,39);
        part(x+.69,y+.48,z-2.02,.47,.037,.47,0x1a2529,40,1,pi/2);
        for(let k=-3;k<=3;k++)part(x+.69,y+.48+k*.056,z-2.06,.48,.014,.015,steel);
      }else if(random()<.28){
        part(x,y+1.1,z-1.77,1.6,.039,.039,steel);
        for(let k=0;k<3;k++)part(x-.48+k*.49,y+.83,z-1.8,.41,.47+random()*.36,.034,[0xcccac1,0xad5b36,0x629598,0x293640][Math.floor(random()*4)]);
      }
    }
   }
   const h=4.4+floors*2.9;
   part(cx,h,frontZ-.8,width,.26,2.13,0xaab6b5);
   for(let j=0;j<=count;j+=4){
     const x=cx-width/2+j*bay+.19;
     part(x,h/2,frontZ-1.64,.14,h,.14,0x67807c,30,1);
     for(let y=1;y<h;y+=2.9)part(x,y,frontZ-1.64,.18,.06,.18,steel,30,1);
   }
   label(cx+width/2-3.2,3.24,frontZ-1.53,pi,5.7,1.59,'东 堤　'+block,'NANBU   /   EAST QUAY     •     BLK '+block,'#123e41','#d9f4dc',1.2);
   for(let x=cx-width/2+1;x<cx+width/2;x+=6){
     part(x,4.12,frontZ-.66,2,.058,.12,0xb3fff1,48,0,0,0,0,2);
     shade(x,.014,frontZ+.52,2.8,2.7,.76);
   }
 }
 // Bus-strip lettering, cast iron drains and double yellow kerb markings.
 for(const z of [-30.31,-30.51,-39.68,-39.48])part(-10,.017,z,136,.009,.085,0xe3b550);
 for(let x=-53;x<25;x+=4){
   part(x,.022,-30.09,1.03,.028,.18,coal);
   for(let k=-6;k<=6;k++)part(x+k*.073,.042,-30.09,.025,.02,.18,steel);
 }
 for(const x of [-46,-17,18]){
   const m=label(x,.021,-32.1,0,4.4,1.55,'慢　行','S L O W','#171b22','#838688',.38);m.rotation.x=-pi/2;
 }
 for(const [x,z] of [[-20,-29.4],[40,-29.4],[-28,-40.6],[10,-40.6]]){
   part(x,.49,z,.34,.98,.34,steel,30,3);
   for(let k=0;k<3;k++)part(x,1.12+k*.2,z,.28,.08,.28,k===1?coal:orange,30,1);
   label(x,2.72,z+.12,0,1.75,.55,'东 堤 路','EAST QUAY ROAD','#104940','#ddf9ed');
   shade(x,.134,z,1.7,1.4,.62);
 }
 // Projecting market roof, corrugated fascia, service signs and a strip of awning.
 for(const z of [-22.44,-5.56]){
   part(4,4.86,z,13.02,.57,.17,0x215852);
   part(4,4.5,z,13.12,.054,.18,0xffc278,48,0,0,0,0,2.3);
   const sign=z< -14?-1:1;
   label(4,4.94,z+sign*.102,sign===1?0:pi,10.25,1.21,'東  堤  熟  食  中  心','E A S T   Q U A Y      /      H A W K E R   C E N T R E','#103b38','#f3daa6',1.52);
   for(let j=0;j<26;j++)part(-2.25+j*.5,4.1,z+sign*.44,.497,.071,1.06,j%2?0xc7ad73:0x27635b,30,0,sign*.32);
   for(let j=0;j<26;j++)part(-2.25+j*.5,3.84,z+sign*.94,.497,.23,.048,j%2?0xc7ad73:0x27635b);
   for(const x of [-1.8,9.8]){
    part(x,2.25,z,.14,4.5,.14,steel,30,1);
    part(x,1.16,z,.17,.12,.17,orange,30,1);
   }
 }
 for(let j=0;j<16;j++){
  part(-2.05,2.4,-6.5-j,.14,4.8,.063,steel);
  part(-2.14,3.29,-6.5-j,.12,.67,.89,0x36595a);
 }
 label(-2.27,2.01,-13.9,-pi/2,5.1,1.83,'南 埠 夜 班','NIGHT SERVICE     /     22:00 — 06:00','#9f3922','#ffe0a5',1.1);
 label(-2.67,3.72,-7,pi,1.07,2.35,'麵','TAN   KEE','#bd4623','#ffedbc',1.75);
 part(-2.59,4.96,-7,1.23,.09,.11,steel);
 for(const x of [-3.06,-2.3])part(x,4.82,-7,.025,.35,.025,steel);
 light(-3.3,3,-6.65,0xff7540,28,10);
 light(-13,3.1,-2.1,0x6be6dc,34,13);
 light(4,3.5,-22.8,0xffbb79,34,12);
 // Subdivide the old spherical tree crowns into arching tropical fronds.
 for(const o of scene.children){
   if(o.geometry?.type==='SphereGeometry'&&[1.8,4].includes(o.geometry.parameters.radius)&&o.position.y>6&&o.position.y<7)o.visible=false;
 }
 const verts=[],colors=[];
 function leaflet(a,b,c,color){
   const col=new T.Color(color);verts.push(...a,...b,...c);
   for(let i=0;i<3;i++)colors.push(col.r,col.g,col.b);
 }
 function palm(x,y,z,scale){
   for(let i=0;i<16;i++){
    const angle=2.4*i,cs=Math.cos(angle),sn=Math.sin(angle),rise=1.4+random()*2.2,len=(2.5+random()*1.45)*scale;
    const pos=(t,k=0)=>[x+cs*len*t-sn*k,y+rise*t-3.37*t*t-Math.abs(k)*.62,z+sn*len*t+cs*k];
    for(let j=0;j<23;j++){
     const t=j/23,w=scale*(.05+.41*Math.sin(t*pi)**.8);
     for(const sign of [-1,1]){
       const a=pos(t),b=pos(t+.053),c=pos(t+.105,w*sign);
       leaflet(a,b,c,[0x2a5643,0x255340,0x326a57,0x4b7450][Math.floor(random()*4)]);
     }
    }
   }
 }
 for(const x of [-55,-38,-18,2,18])palm(x,6.6,-48.3,1);
 for(const z of [3,24,46,64])palm(10.6,6.5,z,1.25);
 for(const [x,z] of [[-8.7,-1.2],[-9.8,-1.2],[-2.7,-9],[-2.7,-10.1],[9.8,-22.8],[-22,-.93],[-23,-.93],[-38,-.93]]){
  part(x,.32,z,.64,.64,.64,0x88563a,30,3);
  part(x,.62,z,.7,.11,.7,0xcb8760,30,1);
  part(x,1,z,.093,1,.093,0x624729,29,1);palm(x,1.43,z,.31);shade(x,.018,z,1.35,1.37,.86);
 }
 const crown=new T.BufferGeometry();
 crown.setAttribute('position',new T.Float32BufferAttribute(verts,3));crown.setAttribute('color',new T.Float32BufferAttribute(colors,3));crown.computeVertexNormals();
 const leaves=new T.Mesh(crown,new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.62}));
 leaves.userData.temp=27;scene.add(leaves);
 let instances=0;
 for(const {items,lit,shape,temp} of batches.values()){
   const mat=lit?new T.MeshBasicMaterial({color:new T.Color().setScalar(lit)}):new T.MeshStandardMaterial({roughness:.66,metalness:.12});
   const group=new T.InstancedMesh(geo[shape],mat,items.length);
   items.forEach(([m,c],i)=>{group.setMatrixAt(i,m);group.setColorAt(i,c)});
   group.userData.temp=temp;group.castShadow=!lit;group.receiveShadow=true;group.computeBoundingSphere();
   scene.add(group);instances+=items.length;
 }
 const performers=scene.children.filter(o=>o.userData.perform);
 const wet=wetRoad(scene);
 return {instances,update(t,thermal,full){
   for(const p of performers)p.userData.perform(t);
   wet.visible=full&&!thermal;wet.material.uniforms.elapsed.value=t;
   fans.forEach((f,i)=>f.rotation.y=t*(2.8+i*.25));
   for(const m of mist){
    m.visible=!thermal;
    if(!m.isSprite)continue;
    const i=m.userData.steam,a=(t*.45+i*.369)%1;
    m.position.set(-.35+.1*Math.sin(t*1.1+i)+.17*a,1.38+.85*a,(i%2?-21.17:-19.98)+.07*Math.cos(i+t));
    m.material.opacity=.105*Math.sin(pi*a);m.scale.setScalar(.13+.36*a);
   }
 }};
}

export function lighting(scene,renderer){
 const random=rng(47);
 const grit=paint(512,512,(g,w,h)=>{
   const data=g.createImageData(w,h);
   for(let i=0;i<data.data.length;i+=4){
    const gray=132+random()*93+random()*30;
    data.data.set([gray,gray,gray,255],i);
   }
   g.putImageData(data,0,0);
   for(let i=0;i<2300;i++){
     const x=random()*512,y=random()*512;
     g.fillStyle='rgba(24,18,12,.17)';g.fillRect(x,y,.7+random()*2,random()*3);
   }
 });
 grit.wrapS=grit.wrapT=T.RepeatWrapping;grit.repeat.set(65,46);grit.colorSpace=T.NoColorSpace;
 const stucco=paint(512,512,g=>{
   g.fillStyle='#dedcd3';g.fillRect(0,0,512,512);
   for(let i=0;i<1100;i++){
     const x=random()*512,y=random()**4*512;
     g.fillStyle='rgba(47,39,28,.048)';g.fillRect(x,y,random()*6,random()*90);
   }
   for(let i=0;i<26000;i++){
     g.fillStyle='rgba(42,32,25,.13)';g.fillRect(random()*512,random()*512,random()*2,random()*2);
   }
 });
 stucco.wrapS=stucco.wrapT=T.RepeatWrapping;stucco.repeat.set(1,1);
 for(const o of scene.children){
   if(!o.isMesh||!o.visible)continue;
   const mat=o.material,dim=o.geometry.parameters;
   if(o.geometry.type==='PlaneGeometry'&&dim.width===420&&dim.height===300){
     mat.map=grit;mat.bumpMap=grit;mat.bumpScale=.022;mat.roughnessMap=grit;mat.roughness=.66;
     mat.color.set(0x3c444d);mat.metalness=.13;
   }
   if(mat.isMeshStandardMaterial&&!mat.map&&dim?.height>=2.8&&dim.height<=6&&dim.width>.35&&o.geometry.type==='BoxGeometry'){
     mat.map=stucco;mat.bumpMap=stucco;mat.bumpScale=.009;
   }
   if(mat.isMeshStandardMaterial||Array.isArray(mat)){
     o.receiveShadow=true;
     o.castShadow=o.geometry.type!=='PlaneGeometry'&&Math.abs(o.position.z)<42&&o.position.x<22;
   }
 }
 const key=new T.DirectionalLight(0xc4d9ff,1.05);
 key.position.set(-5,31,-34);key.target.position.set(-14,0,-10);scene.add(key,key.target);
 key.castShadow=true;key.shadow.mapSize.set(2048,2048);
 Object.assign(key.shadow.camera,{left:-34,right:34,top:30,bottom:-30,near:.5,far:100});
 key.shadow.camera.updateProjectionMatrix();key.shadow.normalBias=.042;key.shadow.bias=-.0003;
 renderer.shadowMap.enabled=true;renderer.shadowMap.type=T.PCFShadowMap;
 const keyMarket=new T.SpotLight(0xffd29d,55,10,1.05,.78,2);
 keyMarket.position.set(2.6,4.52,-18.3);keyMarket.target.position.set(-.2,1,-19.5);
 keyMarket.castShadow=true;keyMarket.shadow.mapSize.set(1024,1024);keyMarket.shadow.normalBias=.012;
 scene.add(keyMarket,keyMarket.target);
}
