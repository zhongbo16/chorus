import * as T from 'three';

// Meshes are local to a performer. The original world owns NPC placement and collision.
export function person(root,{coat,pants,skin,hair,seated,apron}){
 const clothes=new Map();
 const mat=c=>{
  if(!clothes.has(c))clothes.set(c,new T.MeshStandardMaterial({color:c,roughness:.82}));
  return clothes.get(c);
 };
 const ballGeo=new T.SphereGeometry(1,16,12);
 function piece(g,geometry,c,x,y,z,temp=31){
   const m=new T.Mesh(geometry,mat(c));m.position.set(x,y,z);m.userData.temp=temp;m.castShadow=true;m.receiveShadow=true;g.add(m);return m;
 }
 function ball(g,c,x,y,z,a,b,d,t){const m=piece(g,ballGeo,c,x,y,z,t);m.scale.set(a,b,d);return m}
 function limb(g,c,a,b,r1,r2,t=31){
   const start=new T.Vector3(...a),end=new T.Vector3(...b),mid=start.clone().lerp(end,.5),v=end.sub(start);
   const m=piece(g,new T.CylinderGeometry(r2,r1,v.length(),12),c,...mid.toArray(),t);
   m.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),v.normalize());return m;
 }
 const hip=seated?.49:.89,head=new T.Group(),dark=0x202122,cloth=0xd7cbaa;
 head.position.set(0,hip+.738,.044);root.add(head);
 const tint=new T.Color(skin).multiplyScalar(.55);
 const grey=0x555250;
 ball(root,pants,0,hip,0,.172,.135,.122);
 ball(root,coat,0,hip+.27,0,.206,.34,.136);
 ball(root,coat,0,hip+.466,0,.229,.109,.128);
 limb(root,skin,[0,hip+.49,.008],[0,hip+.67,.045],.074,.062,34);
 ball(root,coat,0,hip+.534,0,.126,.045,.098);
 ball(head,skin,0,0,0,.104,.135,.112,34.5);
 ball(head,skin,0,-.061,.031,.087,.086,.081,34.5);
 ball(head,hair,0,.069,-.022,.111,.088,.107);
 ball(head,hair,0,.045,-.079,.098,.105,.052);
 ball(head,skin,0,-.014,.112,.015,.033,.02,34);
 ball(head,skin,0,-.036,.123,.018,.011,.014,34);
 ball(head,0x783f36,0,-.077,.111,.027,.0038,.004);
 if(apron){
   ball(head,grey,0,-.059,.109,.032,.009,.0055);
   ball(root,cloth,0,hip+.22,.107,.17,.247,.048);
   piece(root,new T.BoxGeometry(.335,.4,.018),cloth,0,hip-.08,.136);
   piece(root,new T.BoxGeometry(.127,.101,.009),0xb4aa8c,.07,hip+.04,.161);
   piece(root,new T.BoxGeometry(.094,.009,.008),0x954939,.07,hip+.078,.168);
   limb(head,dark,[-.022,0,.122],[.022,0,.122],.0025,.0025);
 }
 for(const side of [-1,1]){
   ball(head,skin,side*.101,-.017,0,.019,.033,.025,34);
   ball(head,hair,side*.089,.035,-.017,.021,.055,.067);
   ball(head,0x332623,side*.041,-.004,.106,.0145,.0046,.004);
   ball(head,0x261915,side*.042,-.006,.109,.005,.005,.004);
   ball(head,hair,side*.044,.014,.104,.025,.005,.004).rotation.z=-side*.092;
   if(apron){
    piece(head,new T.TorusGeometry(.028,.0024,6,20),dark,side*.043,-.005,.119);
    limb(head,dark,[side*.07,0,.12],[side*.102,.009,0],.0025,.002);
    limb(root,cloth,[side*.108,hip+.401,.13],[side*.122,hip+.55,.042],.019,.022);
   }
   const knee=[side*.109,seated?.50:.483,seated?.389:.018];
   const foot=[side*.112,.097,seated?.415:-.022];
   limb(root,pants,[side*.089,hip,0],knee,.099,.073);
   limb(root,pants,knee,foot,.076,.061);
   ball(root,pants,...knee,.077,.075,.079);
   ball(root,dark,foot[0],.068,foot[2]+.051,.077,.067,.14);
   ball(root,0x605d50,foot[0],.031,foot[2]+.051,.079,.022,.143);
   const shoulder=[side*.198,hip+.465,.004],elbow=[side*.249,hip+.193,apron?.134:seated?.134:.018];
   const hand=[side*(apron?.166:.213),hip+(apron?.233:seated?.125:-.072),apron?.411:seated?.338:.087];
   ball(root,coat,...shoulder,.084,.088,.09);
   limb(root,coat,shoulder,elbow,.084,.062);
   ball(root,coat,...elbow,.064,.065,.065);
   limb(root,skin,elbow,hand,.055,.036,34);
   ball(root,skin,...hand,.048,.051,.057,34);
 }
 if(apron){
   const ladle=new T.Group();root.add(ladle);ladle.position.set(.17,hip+.24,.417);
   limb(ladle,0x6f4931,[0,.021,-.031],[.046,.086,.335],.013,.009);
   ball(ladle,0x879298,.046,.086,.335,.065,.025,.067,51);
   root.userData.perform=t=>{ladle.rotation.y=Math.sin(t*1.68)*.55;ladle.rotation.x=.04+Math.cos(t*1.68)*.13;head.rotation.x=.29+.09*Math.sin(t*.84);head.rotation.y=.16*Math.sin(t*.71)};
 }else root.userData.perform=t=>{head.rotation.y=.31*Math.sin(t*.49+hip);head.rotation.x=.095+.071*Math.cos(t*.8)};
}
