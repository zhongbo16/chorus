#include <stdio.h>
#include <cmath>
#include <vector>
#include <algorithm>
using namespace std;
using V=float __attribute__((ext_vector_type(3)));
V v(float x,float y,float z){return V{x,y,z};}
float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
V cross(V a,V b){return a.yzx*b.zxy-a.zxy*b.yzx;}
V norm(V a){return a/sqrtf(dot(a,a)+1e-14f);}
V nonlin(V a,float e){return v(powf(a.x,e),powf(a.y,e),powf(a.z,e));}
float f(){float a;fread(&a,4,1,stdin);return a;}
V rgb(){float x=f(),y=f(),z=f();return v(x,y,z);}
struct Img{int w,h;unsigned char*p;V read(float x,float y,float&alpha){auto q=p+4*(int((x-floor(x))*w)%w+w*(int((y-floor(y))*h)%h));alpha=q[3]/255.f;V c=v(q[0],q[1],q[2])/255.f;return c*c;}};
struct M{V base,lit;float a;int t,e;};
struct L{V p,c;float power,r;};
const int W=1600,H=900;
float dep[H][W],wet[H][W];V buf[H][W],mirror[H][W];
int main(int argc,char**argv){
vector<Img>tex;vector<M>mat;vector<L>lights;
for(int i=f();i--;){int w=f(),h=f();auto a=new unsigned char[4*w*h];fread(a,4,w*h,stdin);tex.push_back({w,h,a});}
for(int i=f();i--;){L l;l.p=rgb();l.c=rgb();l.power=f();l.r=f();lights.push_back(l);}
for(int i=f();i--;){M m;m.base=rgb();m.a=f();m.lit=rgb();m.lit*=f();m.t=f();m.e=f();f();mat.push_back(m);}
V eye=v(3.95,1.72,-17.12),target=v(-.28,1.85,-19.88);
if(argc>1){eye=v(-4.7,1.49,-27.4);target=v(2,3.3,-17);}
V fw=norm(target-eye),rt=norm(cross(fw,v(0,1,0))),up=cross(rt,fw);
for(int pass=0;pass<2;pass++){
rewind(stdin);
for(int i=f();i--;){int w=f(),h=f();fseek(stdin,w*h*4,SEEK_CUR);}
int nl=f();fseek(stdin,32*nl,SEEK_CUR);int nm=f();fseek(stdin,44*nm,SEEK_CUR);
fill(&dep[0][0],&dep[0][0]+W*H,0);
float src[25],a[25];
while(fread(src,4,25,stdin)==25){
 if(pass==0){
 if(max(src[1],max(src[9],src[17]))<.11f)continue;
 for(int i=0;i<3;i++)src[8*i+1]*=-1;
 }
 float clip[4][8];int count=0;
 for(int i=0;i<3;i++){
 auto p=src+8*i,q=src+8*((i+1)%3);
 float z=dot(v(p[0],p[1],p[2])-eye,fw)-.06f,t=dot(v(q[0],q[1],q[2])-eye,fw)-.06f;
 if(z>=0)copy(p,p+8,clip[count++]);
 if((z>=0)!=(t>=0)){for(int k=0;k<8;k++)clip[count][k]=p[k]+(q[k]-p[k])*z/(z-t);count++;}
 }
 for(int tri=1;tri+1<count;tri++){
 copy(clip[0],clip[0]+8,a);copy(clip[tri],clip[tri]+8,a+8);copy(clip[tri+1],clip[tri+1]+8,a+16);a[24]=src[24];

 V pts[3],coords[3];float x[3],y[3],z[3];bool ok=true;
 for(int i=0;i<3;i++){auto p=a+8*i;pts[i]=v(p[0],p[1],p[2]);V b=pts[i]-eye;z[i]=dot(fw,b);if(z[i]<0.02)ok=false;x[i]=W*.5+dot(b,rt)*780/z[i];y[i]=H*.5-dot(b,up)*780/z[i];}
 if(!ok)continue;
 int l=max(0,(int)floor(*min_element(x,x+3))),r=min(W-1,(int)ceil(*max_element(x,x+3))),t=max(0,(int)floor(*min_element(y,y+3))),b=min(H-1,(int)ceil(*max_element(y,y+3)));
 if(l>r||t>b)continue;
 float den=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2]);if(abs(den)<1e-6)continue;
 V n=norm(cross(pts[1]-pts[0],pts[2]-pts[0]));if(dot(n,eye-pts[0])<0)n=-n;
 M m=mat[(int)a[24]];
 for(int j=t;j<=b;j++)for(int i=l;i<=r;i++){
 float u=((y[1]-y[2])*(i-x[2])+(x[2]-x[1])*(j-y[2]))/den,w=((y[2]-y[0])*(i-x[2])+(x[0]-x[2])*(j-y[2]))/den,h=1-u-w;
 if(min(u,min(w,h))<-.00001)continue;
 u/=z[0];w/=z[1];h/=z[2];float d=u+w+h;if(d<=dep[j][i])continue;
 u/=d;w/=d;h/=d;V p=u*pts[0]+w*pts[1]+h*pts[2];
 if(!pass){p.y=-p.y;n.y=-n.y;}
 auto val=[&](int k){return u*a[k]+w*a[k+8]+h*a[k+16];};
 float s=val(3),q=val(4),alpha=m.a;V c=m.base*v(val(5),val(6),val(7)),e=m.lit;
 if(m.t>=0)c*=tex[m.t].read(s,q,alpha);
 if(m.e>=0)e*=tex[m.e].read(s,q,alpha);
 if(alpha<.47)continue;
 V light=v(.15,.21,.30)*(.69f+.31f*n.y);
 V spec=0,view=norm(eye-p);
 for(auto&k:lights){
 V dir=k.p-p;float dd=dot(dir,dir);if(dd>=k.r*k.r||dot(dir,n)<=0)continue;
 dir=norm(dir);
 V power=k.c*(k.power*.60f/(dd+.35f))*powf(1-dd/(k.r*k.r),2);
 light+=power*dot(dir,n);
 spec+=power*powf(max(0.f,dot(norm(dir+view),n)),32)*.14f;
 }
 float fog=expf(-.006f/d);
 V tone=(c*light+e*.82f+spec)*fog+v(.044,.09,.15)*(1-fog);
 if(!pass)mirror[j][i]=tone;
 else{
  buf[j][i]=tone;
  wet[j][i]=0;
  if(a[24]==0 && p.y<.01){
   float w=clamp(.45f+.23f*sin(p.x*2.8f+p.z*2.2f)+.16f*sin(p.z*4.2f-p.x*1.4f)+.12f*sin(p.x*12.2f+p.z*9.7f),.0f,1.f);
   wet[j][i]=w;
  }
 }
 dep[j][i]=d;
 }
}
}
}
for(int y=0;y<H;y++)for(int x=0;x<W;x++){
 V c=dep[y][x]?buf[y][x]:v(.018,.042,.078);
 if(wet[y][x]>0){
 V reflect=0; float amount=wet[y][x];
 for(int k=0;k<13;k++){
 int xx=clamp(x+int((4-amount*3)*sin(125.3*k+7.3*y+x*.4)),0,W-1);
 int yy=clamp(y+int((31-amount*21)*cos(23.1*k+.21*x+y*2.1)),0,H-1);
 reflect+=mirror[yy][xx]/13.f;
 }
 c=c*(1-.62f*amount)+reflect*(.036f+.26f*amount);
 }
 V glow=0;
 for(int k=0;k<72;k++){float a=k*2.4f,r=.55f*k;int xx=clamp(int(x+r*cos(a)),0,W-1),yy=clamp(int(y+r*sin(a)),0,H-1);V b=buf[yy][xx];if(dot(b,b)>1.3)glow+=b*.003f;}
 c=(c+glow)*.86f;
 c=c*(2.51f*c+.03f)/(c*(2.43f*c+.59f)+.14f);
 c=nonlin(c,.4545f)*255;
 for(int k=0;k<3;k++)putchar(clamp(int(c[k]),0,255));
}
}
