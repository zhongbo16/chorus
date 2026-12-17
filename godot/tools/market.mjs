import * as T from 'three';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';
export function detail(scene,colliders){
 let seed=4291;const rnd=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296);
 const pi=Math.PI,metal=0x85928f,black=0x192324,iron=0x3a4949,red=0xb44527,cream=0xe3d7ad;
 const groups=new Map(),V=(...a)=>new T.Vector3(...a);
 function add(geo,c,x,y,z,rx=0,ry=0,rz=0,kind='solid'){
  geo.rotateX(rx).rotateY(ry).rotateZ(rz).translate(x,y,z);
  const g=geo.index?geo.toNonIndexed():geo;
  g.deleteAttribute('uv');
  const colors=new Float32Array(g.attributes.position.count*3),t=new T.Color(c);
  for(let j=0;j<colors.length;j+=3)t.toArray(colors,j);
  g.setAttribute('color',new T.BufferAttribute(colors,3));
  const key=kind+Math.floor(z/9)+'_'+Math.floor(x/12);
  if(!groups.has(key))groups.set(key,{kind,list:[]});
  groups.get(key).list.push(g);
 }
 const box=(x,y,z,w,h,d,c,...r)=>add(new T.BoxGeometry(w,h,d),c,x,y,z,...r);
 const can=(x,y,z,r,h,c,r2=r)=>add(new T.CylinderGeometry(r,r2,h,20),c,x,y,z);
 const ring=(x,y,z,r,t,c,a=0,b=0)=>add(new T.TorusGeometry(r,t,6,32),c,x,y,z,a,b);
 function rod(a,b,r,c){
  const u=V(...a),v=V(...b),mid=u.clone().lerp(v,.5);
  const g=new T.CylinderGeometry(r,r,u.distanceTo(v),8);
  g.applyQuaternion(new T.Quaternion().setFromUnitVectors(V(0,1,0),v.sub(u).normalize()));
  add(g,c,...mid.toArray());
 }
 function collider(x,z,w,d,h){colliders.push({min:{x:x-w/2,y:0,z:z-d/2},max:{x:x+w/2,y:h,z:z+d/2},climb:false,occluder:true})}
 function lamp(x,y,z,c,p,r){const l=new T.PointLight(c,p,r);l.position.set(x,y,z);scene.add(l)}
 function sign(x,y,z,w,h,yaw,title,sub,bg,ink){
  const cvs=document.createElement('canvas');cvs.width=768;cvs.height=Math.round(768*h/w);
  const g=cvs.getContext('2d'),H=cvs.height;
  g.fillStyle=bg;g.fillRect(0,0,768,H);g.strokeStyle=ink;g.lineWidth=3;g.strokeRect(10,10,748,H-20);
  g.fillStyle=ink;g.textAlign='center';g.textBaseline='middle';g.font='bold '+Math.floor(H*.43)+'px PingFang SC, sans-serif';g.fillText(title,384,H*.4,690);
  g.font='bold '+Math.floor(H*.145)+'px Helvetica';g.fillText(sub,384,H*.78,680);
  for(let j=0;j<9000;j++){g.fillStyle='rgba(40,23,10,0.12)';g.fillRect(768*rnd(),H*rnd(),rnd()*5,rnd()*3)}
  const map=new T.CanvasTexture(cvs);map.colorSpace=T.SRGBColorSpace;
  const m=new T.Mesh(new T.PlaneGeometry(w,h),new T.MeshBasicMaterial({map,side:T.DoubleSide}));m.position.set(x,y,z);m.rotation.y=yaw;scene.add(m);
 }
 // Cast terrazzo pots with individually curved, folded leaf blades.
 function pot(x,z,s){
  can(x,.235*s,z,.27*s,.47*s,0x915942,.185*s);can(x,.47*s,z,.285*s,.075*s,0xc7855c);can(x,.511*s,z,.25*s,.018,0x241812);
  for(let j=0;j<31;j++){
   const angle=j*2.4,reach=(.28+.49*rnd())*s,H=(.46+.75*rnd())*s,shade=[0x30664b,0x496b28,0x78a14e,0x235236,0x5a8034][j%5];
   function pt(k,side){let f=k/8,bend=reach*f*f,w=Math.sin(pi*f)*s*.085*side;
    return [x+Math.cos(angle)*bend-Math.sin(angle)*w,s*.51+H*(f+.28*Math.sin(f*pi))-.49*bend+.18*Math.abs(w),z+Math.sin(angle)*bend+Math.cos(angle)*w]}
   for(const side of [-1,1]){
    const points=[];
    for(let i=0;i<8;i++)points.push(...pt(i,0),...pt(i,side),...pt(i+1,side),...pt(i,0),...pt(i+1,side),...pt(i+1,0));
    const geo=new T.BufferGeometry();geo.setAttribute('position',new T.Float32BufferAttribute(points,3));geo.computeVertexNormals();
    add(geo,shade,0,0,0,0,0,0,'leaf');
   }
  }
  collider(x,z,.49*s,.49*s,.55*s)
 }
 for(const p of [[-2.52,-22.66,1.24],[-2.98,-22.55,.76],[.61,-22.65,.93],[8.62,-22.6,1.45],[-2.65,-13.2,1.3],[-2.45,-9.2,1],[-2.58,-6.1,.8],[10.4,-21.9,1.3]])pot(...p);
 // Ribbed steel drain and a shallow granite apron.
 for(let i=0;i<24;i++){
  box(-1.75+i*.5,.022,-22.62,.492,.048,1.1,[0x746f68,0x666960,0x696b66][i%3]);
  box(-1.75+i*.5,.017,-23.3,.497,.031,.22,black);
  for(let j=0;j<8;j++)box(-1.97+i*.5+j*.062,.036,-23.3,.024,.014,.217,metal);
 }
 for(const x of [-1.3,1.9,6.8,9.3]){
  can(x,.38,-23.61,.058,.75,iron);can(x,.73,-23.61,.064,.097,0xffbb53);can(x,.045,-23.61,.105,.09,black);collider(x,-23.61,.15,.15,.8)
 }
 // Service wall with condenser units and insulated copper runs.
 for(const z of [-20.5,-18.9,-11.3,-9.8]){
  box(-2.39,2.4,z,.5,.76,1.22,0xb4b09c);
  box(-2.651,2.4,z,.03,.69,1.15,iron);
  for(let i=0;i<6;i++)ring(-2.7,2.4,z-.15,.055+i*.046,.009,metal,0,pi/2);
  for(let j=0;j<11;j++)box(-2.694,2.4,z+.39,.056,.02,.29,metal,0,0,.2);
  for(const d of [-.43,.43]){
   box(-2.39,1.986,z+d,.72,.069,.066,iron);rod([-2.12,1.54,z+d],[-2.69,1.97,z+d],.027,iron);
  }
  rod([-2.42,2.78,z+.46],[-2.42,3.96,z+.46],.033,0xb48a62);
 }
 for(let i=0;i<3;i++)rod([-2.32-i*.09,3.93,-22],[-2.32-i*.09,3.93,-6],.04,iron);
 for(const z of [-21.79,-17.52,-7.6]){
  can(-2.28,2.29,z,.087,4.58,0x877767);
  for(let y=.25;y<4.5;y+=.82)can(-2.28,y,z,.099,.06,iron)
 }
 box(-2.27,1.21,-20.29,.19,.77,1.28,black);
 sign(-2.38,1.21,-20.29,1.23,.69,-pi/2,'后 勤 通 道','SERVICE  /  47B','#174541','#f0ddac');
 box(-.68,2.12,-22.02,2.27,1,.10,iron);
 for(const x of [-1.65,.27])can(x,2.99,-22.02,.014,.86,black);
 sign(-.68,2.12,-22.08,2.21,.94,pi,'南 埠  ·  47','EAST QUAY   /   OPEN 24 H','#9d3922','#ffe7b3');
 for(const z of [-21.7,-16.5,-11.8,-6.5]){
  box(-2.36,3.42,z,.37,.14,1.5,black);
  box(-2.38,3.34,z,.31,.043,1.39,0xffd697,0,0,0,'lit');
  lamp(-2.78,3.15,z,0xffb371,13,5)
 }
 // A pair of commuter bikes at the market wall.
 function bike(x,z,c){
  const p=(a,b)=>[x,b,z+a],tube=(a,b,r,col=c)=>rod(p(...a),p(...b),r,col);
  for(let k of [-.54,.54]){
   ring(x,.344,z+k,.322,.024,black,0,pi/2);ring(x,.344,z+k,.293,.01,metal,0,pi/2);
   for(let i=0;i<18;i++)tube([k,.344],[k+.292*Math.sin(i*pi/9),.344+.292*Math.cos(i*pi/9)],.0027,metal)
  }
  const a=[-.54,.344],b=[-.12,.3],d=[-.24,.77],e=[.385,.74];
  for(const [u,v] of [[a,b],[b,d],[a,d],[d,e],[b,e],[e,[.54,.344]]])tube(u,v,.019);
  tube(d,[-.28,.88],.014,metal);box(x,.88,z-.28,.17,.063,.24,black);
  tube(e,[.35,1.02],.014,metal);rod([x-.25,1.02,z+.35],[x+.25,1.02,z+.35],.019,black);
  ring(x-.036,.3,z-.12,.1,.012,iron,0,pi/2);
  box(x,.77,z+.584,.34,.026,.255,iron);
  for(let j=0;j<5;j++)for(let side of [-1,1])box(x+side*.166,.775+j*.038,z+.584,.011,.012,.255,iron);
  collider(x,z,.35,1.79,1)
 }
 bike(-2.89,-19.55,0xd48f31);bike(-2.86,-17.31,0x638f82);
 // Lit hanging globe string, with brass collars and tassels.
 for(let i=0;i<=10;i++){
  const x=-1.27+i*1.05,y=3.36-.32*Math.sin(i*pi/10),z=-22.78;
  if(i>0)rod([x-1.05,3.36-.32*Math.sin((i-1)*pi/10),z],[x,y,z],.012,black);
  can(x,(y+3.98)/2,z,.01,3.98-y,iron);can(x,y-.12,z,.081,.39,0x682d16);
  add(new T.SphereGeometry(.183,20,14).scale(1,1.14,1),i%3?0xff4920:0xffb85d,x,y-.12,z,0,0,0,'lit');
  for(let j=-3;j<=3;j++)ring(x,y-.12+j*.05,z,.184*Math.sqrt(1-(j*.24)**2),.004,0x992814,pi/2);
  can(x,y-.404,z,.016,.14,red);
  if(i%3===0)lamp(x,y-.38,z-.12,0xff5220,7,3.4)
 }
 // Ribbed insulated stock pots, condiment shelves, individual tickets.
 for(const z of [-19.8,-16.2,-12.6,-9]){
  for(const y of [1.42,1.92]){
   box(-1.64,y,z,.32,.043,3.14,metal);
   for(let i=0;i<16;i++){
    let Z=z-1.41+i*.183,r=.04+.03*rnd(),h=.118+.14*rnd();
    can(-1.595,y+.024+h/2,Z,r,h,[0x683222,0x34341a,0xd28e33,0xdfcd9f][i%4]);
    can(-1.595,y+.04+h,Z,r*.76,.038,i%3?red:cream);
    can(-1.595,y+.025+h*.47,Z,r+.002,h*.31,cream);
   }
  }
  box(-1.36,2.33,z,.86,.35,3.25,iron);
  for(let j=0;j<21;j++)box(-.92,2.34,z-1.5+.15*j,.026,.31,.041,metal,.21);
  box(-.74,2.056,z,.07,.028,2.87,0xffdb96,0,0,0,'lit');
  for(let i=0;i<7;i++){
   const Z=z-.54-i*.122,y=2.011-.03*rnd();
   box(-.187,y,Z,.012,.154,.108,i%3?cream:0xf1a77a,.08*rnd());
   for(let j=0;j<3;j++)box(-.178,y+.034-j*.021,Z,.005,.005,.071*rnd()+.019,iron);
  }
  for(const Z of [z-.635,z+1.353]){
   can(-.244,1.254,Z,.107,.211,metal);ring(-.244,1.361,Z,.108,.007,cream,pi/2);
   can(-.244,1.364,Z,.095,.01,0x422b16);
   for(let j=0;j<21;j++){
    const X=-.244+.104*(rnd()-.5),a=Z+.11*(rnd()-.5);
    rod([X,1.348,a],[X+.1*(rnd()-.5),1.562+rnd()*.142,a+.13*(rnd()-.5)],.006,0xb68046)
   }
  }
  for(const Z of [z-1.24,z+1.26]){
   can(-1.196,1.24,Z,.205,.33,iron);can(-1.196,1.408,Z,.22,.045,metal,.23);can(-1.196,1.456,Z,.045,.06,black);
   for(let i=0;i<4;i++)ring(-1.196,1.146+i*.05,Z,.207,.004,metal,pi/2)
  }
 }
 // Ventilated reusable produce crates tucked into the corner.
 for(let n=0;n<3;n++){
  const x=-1.18+.024*n,y=.046+n*.303,z=-22.466;
  box(x,y,z,.62,.066,.43,iron);
  for(const dx of [-.29,.29])for(const dz of [-.203,.203])box(x+dx,y+.132,z+dz,.031,.273,.031,iron);
  for(let i=0;i<5;i++)for(const dz of [-.2,.2])box(x,y+.053*i+.053,z+dz,.62,.027,.031,n===1?0xb75124:0x246c68);
  for(let i=0;i<6;i++)box(x-.26+.1*i,y+.138,z-.209,.024,.264,.03,iron);
 }
 collider(-1.15,-22.47,.67,.43,.95);
 // Hand painted status plate on the reverse of the ledger terminal.
 sign(1.2,1.39,-21.532,.87,.52,pi,'界 碑','GRID  04   /   2045','#153446','#7edbda');
 for(let j=0;j<13;j++)box(1.2,.63+.036*j,-21.535,.76,.014,.034,iron);
 for(const {kind,list} of groups.values()){
   const material=new T.MeshStandardMaterial({vertexColors:true,roughness:kind==='leaf'?.47:.55,metalness:kind==='leaf'?0:.12,side:T.DoubleSide});
   if(kind==='lit'){material.emissive.setRGB(.58,.108,.019);material.emissiveIntensity=2.8}
   scene.add(new T.Mesh(mergeGeometries(list),material));
 }
}
