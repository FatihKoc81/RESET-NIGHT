// Küçük yol izleyici: ön izleme (resim) ve ışık haritası pişirme. g++ -O3 -march=native -fopenmp iz.cpp -o iz
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <vector>
#include <algorithm>
#include <random>
#include <string>
using namespace std; typedef float F;
struct V{F x,y,z;V(F a=0):x(a),y(a),z(a){}V(F a,F b,F c):x(a),y(b),z(c){}};
static inline V operator+(V a,V b){return V(a.x+b.x,a.y+b.y,a.z+b.z);}static inline V operator-(V a,V b){return V(a.x-b.x,a.y-b.y,a.z-b.z);}
static inline V operator*(V a,V b){return V(a.x*b.x,a.y*b.y,a.z*b.z);}static inline V operator*(V a,F s){return V(a.x*s,a.y*s,a.z*s);}
static inline F dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}static inline V cross(V a,V b){return V(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
static inline V norm(V a){F l=sqrtf(dot(a,a));return l>1e-20f?a*(1/l):V(0,1,0);}static inline F mx(V a){return max(a.x,max(a.y,a.z));}
struct Tex{int w=0,h=0;vector<unsigned char>d;void at(F u,F v,F*o)const{u-=floorf(u);v-=floorf(v);F X=u*w-.5f,Y=v*h-.5f;int x=floorf(X),y=floorf(Y);F fx=X-x,fy=Y-y;for(int c=0;c<4;c++)o[c]=0;
 for(int j=0;j<2;j++)for(int i=0;i<2;i++){int a=((x+i)%w+w)%w,b=((y+j)%h+h)%h;const unsigned char*p=&d[4*(b*(size_t)w+a)];F k=(i?fx:1-fx)*(j?fy:1-fy)/255;for(int c=0;c<4;c++)o[c]+=k*p[c];}}};
struct Mat{F col[4],rough,metal,em[3],cut;int alb,nor,mr,emt,mode,two;};
struct Tri{V p[3],n[3];F u[6];int m;};
struct Light{int t;V p,d,c;F r,ang,soft;};
vector<Tex>T;vector<Mat>M;vector<Tri>A;vector<Light>L;
static F lin(F c){return c<=.04045f?c/12.92f:powf((c+.055f)/1.055f,2.4f);}F LUT[256];
struct Node{V lo,hi;int l,r,s,n;};vector<Node>B;vector<int>O;
static int build(int s,int n,vector<V>&c){Node q;q.lo=V(1e30f);q.hi=V(-1e30f);V cl(1e30f),ch(-1e30f);
 for(int i=s;i<s+n;i++){Tri&t=A[O[i]];for(int k=0;k<3;k++){V p=t.p[k];q.lo=V(min(q.lo.x,p.x),min(q.lo.y,p.y),min(q.lo.z,p.z));q.hi=V(max(q.hi.x,p.x),max(q.hi.y,p.y),max(q.hi.z,p.z));}V p=c[O[i]];cl=V(min(cl.x,p.x),min(cl.y,p.y),min(cl.z,p.z));ch=V(max(ch.x,p.x),max(ch.y,p.y),max(ch.z,p.z));}
 q.s=s;q.n=n;q.l=q.r=-1;int id=B.size();B.push_back(q);if(n<=4)return id;V e=ch-cl;int ax=e.x>e.y?(e.x>e.z?0:2):(e.y>e.z?1:2);F lo=(&cl.x)[ax],ex=(&e.x)[ax];if(ex<1e-9f)return id;
 const int K=16;int cnt[K]={};V bl[K],bh[K];for(int i=0;i<K;i++){bl[i]=V(1e30f);bh[i]=V(-1e30f);}auto bin=[&](int t){return min(K-1,(int)(((&c[t].x)[ax]-lo)/ex*K));};
 for(int i=s;i<s+n;i++){int b=bin(O[i]);cnt[b]++;Tri&t=A[O[i]];for(int k=0;k<3;k++){V p=t.p[k];bl[b]=V(min(bl[b].x,p.x),min(bl[b].y,p.y),min(bl[b].z,p.z));bh[b]=V(max(bh[b].x,p.x),max(bh[b].y,p.y),max(bh[b].z,p.z));}}
 auto ar=[](V a,V b){V d=b-a;return d.x<0?0:d.x*d.y+d.y*d.z+d.z*d.x;};F best=1e30f;int bi=-1;
 for(int k=1;k<K;k++){V a(1e30f),b(-1e30f),a2(1e30f),b2(-1e30f);int n1=0,n2=0;for(int i=0;i<K;i++){V&x=i<k?a:a2;V&y=i<k?b:b2;x=V(min(x.x,bl[i].x),min(x.y,bl[i].y),min(x.z,bl[i].z));y=V(max(y.x,bh[i].x),max(y.y,bh[i].y),max(y.z,bh[i].z));(i<k?n1:n2)+=cnt[i];}if(!n1||!n2)continue;F co=n1*ar(a,b)+n2*ar(a2,b2);if(co<best){best=co;bi=k;}}
 if(bi<0)return id;auto it=partition(O.begin()+s,O.begin()+s+n,[&](int t){return bin(t)<bi;});int m=it-O.begin()-s;if(m==0||m==n)return id;int l=build(s,m,c),r=build(s+m,n-m,c);B[id].l=l;B[id].r=r;return id;}
struct Hit{F t=1e30f,u=0,v=0;int id=-1;};
static bool alphaok(const Tri&t,F u,F v,unsigned&rs){const Mat&m=M[t.m];if(m.mode==0||m.alb<0){if(m.mode==2){F a=m.col[3];rs=rs*1664525u+1013904223u;return (rs>>8)/16777216.f<a;}return true;}F w=1-u-v;F o[4];T[m.alb].at(t.u[0]*w+t.u[2]*u+t.u[4]*v,t.u[1]*w+t.u[3]*u+t.u[5]*v,o);F a=o[3]*m.col[3];if(m.mode==1)return a>=m.cut;rs=rs*1664525u+1013904223u;return (rs>>8)/16777216.f<a;}
static bool trace(V o,V d,Hit&h,F tmax,bool any,unsigned&rs){V iv(1/d.x,1/d.y,1/d.z);int st[96],sp=0;st[sp++]=0;h.t=tmax;while(sp){const Node&q=B[st[--sp]];F a=(q.lo.x-o.x)*iv.x,b=(q.hi.x-o.x)*iv.x,t0=min(a,b),t1=max(a,b);a=(q.lo.y-o.y)*iv.y;b=(q.hi.y-o.y)*iv.y;t0=max(t0,min(a,b));t1=min(t1,max(a,b));a=(q.lo.z-o.z)*iv.z;b=(q.hi.z-o.z)*iv.z;t0=max(t0,min(a,b));t1=min(t1,max(a,b));if(t1<max(t0,0.f)||t0>h.t)continue;
 if(q.l<0){for(int i=q.s;i<q.s+q.n;i++){const Tri&t=A[O[i]];V e1=t.p[1]-t.p[0],e2=t.p[2]-t.p[0],p=cross(d,e2);F det=dot(e1,p);if(fabsf(det)<1e-14f)continue;F id=1/det;V s=o-t.p[0];F u=dot(s,p)*id;if(u<0||u>1)continue;V k=cross(s,e1);F v=dot(d,k)*id;if(v<0||u+v>1)continue;F tt=dot(e2,k)*id;if(tt<1e-4f||tt>=h.t)continue;if(M[t.m].mode&&!alphaok(t,u,v,rs))continue;h.t=tt;h.u=u;h.v=v;h.id=O[i];if(any)return true;}}
 else{const Node&l=B[q.l];F dl=dot((l.lo+l.hi)*.5f-o,d),dr=dot((B[q.r].lo+B[q.r].hi)*.5f-o,d);if(dl<dr){st[sp++]=q.r;st[sp++]=q.l;}else{st[sp++]=q.l;st[sp++]=q.r;}}}return h.id>=0;}
V skyT(.3f),skyH(.3f),skyG(.1f);Tex envT;F envK=0,envRot=0;
static V sky(V d){if(envK>0){F o[4];envT.at(atan2f(d.x,-d.z)/6.2831853f+.5f+envRot,acosf(max(-1.f,min(1.f,d.y)))/3.14159265f,o);return V(powf(o[0],2.2f),powf(o[1],2.2f),powf(o[2],2.2f))*envK;}F y=d.y;if(y<0)return skyH*(1+y)+skyG*(-y);F k=powf(1-y,3);return skyH*k+skyT*(1-k);}
struct R{mt19937 g;uniform_real_distribution<float>u{0,1};R(unsigned s):g(s){}F operator()(){return u(g);}};
static V cosd(V n,F a,F b){F r=sqrtf(a),p=6.2831853f*b;V t=norm(fabsf(n.x)>.5f?cross(n,V(0,1,0)):cross(n,V(1,0,0))),s=cross(n,t);return norm(t*(r*cosf(p))+s*(r*sinf(p))+n*sqrtf(max(0.f,1-a)));}
struct S{V p,n,g,alb,em;F r,m;};
static S surf(const Hit&h,V o,V d){const Tri&t=A[h.id];const Mat&m=M[t.m];F u=h.u,v=h.v,w=1-u-v;S s;s.p=o+d*h.t;s.g=norm(cross(t.p[1]-t.p[0],t.p[2]-t.p[0]));s.n=norm(t.n[0]*w+t.n[1]*u+t.n[2]*v);if(dot(s.g,s.n)<0)s.g=s.g*-1;F U=t.u[0]*w+t.u[2]*u+t.u[4]*v,W=t.u[1]*w+t.u[3]*u+t.u[5]*v,q[4];
 s.alb=V(m.col[0],m.col[1],m.col[2]);if(m.alb>=0){T[m.alb].at(U,W,q);s.alb=s.alb*V(lin(q[0]),lin(q[1]),lin(q[2]));}s.r=m.rough;s.m=m.metal;if(m.mr>=0){T[m.mr].at(U,W,q);s.r*=q[1];s.m*=q[2];}s.em=V(m.em[0],m.em[1],m.em[2]);if(m.emt>=0){T[m.emt].at(U,W,q);s.em=s.em*V(lin(q[0]),lin(q[1]),lin(q[2]));}
 if(m.nor>=0){T[m.nor].at(U,W,q);V e1=t.p[1]-t.p[0],e2=t.p[2]-t.p[0];F a=t.u[2]-t.u[0],b=t.u[3]-t.u[1],c=t.u[4]-t.u[0],e=t.u[5]-t.u[1],D=a*e-b*c;if(fabsf(D)>1e-12f){V tx=norm((e1*e-e2*b)*(1/D)),by=norm((e2*a-e1*c)*(1/D));tx=norm(tx-s.n*dot(s.n,tx));V bb=cross(s.n,tx);if(dot(bb,by)<0)bb=bb*-1;s.n=norm(tx*(q[0]*2-1)+bb*-(q[1]*2-1)+s.n*max(.05f,q[2]*2-1));}}
 if(dot(s.g,d)>0){s.g=s.g*-1;s.n=s.n*-1;}s.r=max(.05f,s.r);return s;}
static V direct(V p,V n,V g,V alb,V v,F rough,F met,R&r,unsigned&rs){V o(0);for(auto&l:L){V d;F D;V c=l.c;if(l.t==0){d=norm(l.d*-1+V(r()-.5f,r()-.5f,r()-.5f)*l.soft);D=1e29f;}else{V q0=l.p-p;if(dot(q0,q0)>(l.r+.5f)*(l.r+.5f)||dot(n,q0)<-.6f)continue;V q=l.p+V(r()-.5f,r()-.5f,r()-.5f)*l.soft;d=q-p;F d2=dot(d,d);D=sqrtf(d2);if(D>l.r)continue;d=d*(1/D);F w=1-powf(D/l.r,4);c=c*(w*w/max(.05f,d2));if(l.t==2){F ca=dot(d*-1,l.d),cc=cosf(l.ang);if(ca<cc)continue;c=c*(1-(1-ca)/(1-cc));}}
  F nl=dot(n,d);if(nl<=0||dot(g,d)<=0)continue;Hit h;if(trace(p+g*2e-3f,d,h,D-4e-3f,true,rs))continue;V hv=norm(d+v);F a=rough*rough,a2=a*a,nh=max(0.f,dot(n,hv)),dd=nh*nh*(a2-1)+1,DD=a2/(3.14159f*dd*dd),nv=max(.02f,dot(n,v)),k=(rough+1)*(rough+1)/8,G=1/((nl*(1-k)+k)*(nv*(1-k)+k)*4),f=powf(1-max(0.f,dot(hv,v)),5);V F0=V(.04f)*(1-met)+alb*met,Fr=F0+(V(1)-F0)*f;o=o+(alb*((1-met)/3.14159f)+Fr*(DD*G))*c*nl;}return o;}
static V radiance(V o,V d,R&r,int maxb,unsigned&rs,V*fa=0,V*fn=0,F*fd=0){V T1(1),C(0);for(int b=0;b<maxb;b++){Hit h;if(!trace(o,d,h,1e29f,false,rs)){if(b==0&&fd)*fd=1000;V s=sky(d);if(b>0)s=V(min(s.x,20.f),min(s.y,20.f),min(s.z,20.f));C=C+T1*s;if(b==0&&fa){*fa=V(1);*fn=V(0);}break;}if(b==0&&fd)*fd=h.t;S s=surf(h,o,d);if(b==0&&fa){*fa=s.alb;*fn=s.n;}C=C+T1*s.em;V v=d*-1;C=C+T1*direct(s.p,s.n,s.g,s.alb,v,s.r,s.m,r,rs);
  F f=powf(1-max(0.f,dot(s.n,v)),5);V F0=V(.04f)*(1-s.m)+s.alb*s.m,Fr=F0+(V(max(1-s.r,F0.x),max(1-s.r,F0.y),max(1-s.r,F0.z))-F0)*f;F ps=max(.05f,min(.95f,mx(Fr)/(mx(Fr)+mx(s.alb)*(1-s.m)+1e-6f)));V nd;
  if(r()<ps){V rf=d-s.n*(2*dot(d,s.n));F a=s.r*s.r;V t=cosd(rf,0,0);F q=r(),p=r();F ct=sqrtf((1-q)/(1+(a*a-1)*q)),st=sqrtf(max(0.f,1-ct*ct));V tx=norm(fabsf(s.n.x)>.5f?cross(s.n,V(0,1,0)):cross(s.n,V(1,0,0))),ty=cross(s.n,tx);V hv=norm(tx*(st*cosf(6.2831853f*p))+ty*(st*sinf(6.2831853f*p))+s.n*ct);nd=d-hv*(2*dot(d,hv));if(dot(nd,s.g)<=0)break;T1=T1*Fr*(1/ps);}
  else{nd=cosd(s.n,r(),r());if(dot(nd,s.g)<=0)break;T1=T1*s.alb*((1-s.m)/(1-ps));}
  o=s.p+s.g*2e-3f;d=nd;F q=min(1.f,mx(T1));if(b>2){if(r()>q)break;T1=T1*(1/q);}}return C;}
template<class Q>static void rd(FILE*f,Q*p,size_t n){if(fread(p,sizeof(Q),n,f)!=n){fprintf(stderr,"eksik\n");exit(1);}}
static V directL(V p,V n,R&r,unsigned&rs,V&dsum){V o(0);for(auto&l:L){V d;F D;V c=l.c;if(l.t==0){d=norm(l.d*-1+V(r()-.5f,r()-.5f,r()-.5f)*l.soft);D=1e29f;}else{V q0=l.p-p;if(dot(q0,q0)>(l.r+.5f)*(l.r+.5f)||dot(n,q0)<-.6f)continue;V q=l.p+V(r()-.5f,r()-.5f,r()-.5f)*l.soft;d=q-p;F d2=dot(d,d);D=sqrtf(d2);if(D>l.r)continue;d=d*(1/D);F w=1-powf(D/l.r,4);c=c*(w*w/max(.05f,d2));if(l.t==2){F ca=dot(d*-1,l.d),cc=cosf(l.ang);if(ca<cc)continue;c=c*(1-(1-ca)/(1-cc));}}
 F nl=dot(n,d);if(nl<=0)continue;Hit h;if(trace(p+n*3e-3f,d,h,D-6e-3f,true,rs))continue;V k=c*(nl/3.14159f);o=o+k;dsum=dsum+d*((k.x+k.y+k.z)/3);}return o;}
int main(int c,char**v){for(int i=0;i<256;i++)LUT[i]=lin(i/255.f);FILE*f=fopen(v[1],"rb");int nt,nm,na,nl;rd(f,&nt,1);T.resize(nt);for(auto&t:T){rd(f,&t.w,1);rd(f,&t.h,1);t.d.resize(4*(size_t)t.w*t.h);rd(f,t.d.data(),t.d.size());}rd(f,&nm,1);M.resize(nm);rd(f,M.data(),nm);rd(f,&na,1);A.resize(na);rd(f,A.data(),na);rd(f,&nl,1);L.resize(nl);rd(f,L.data(),nl);rd(f,&skyT,1);rd(f,&skyH,1);rd(f,&skyG,1);int et;rd(f,&et,1);rd(f,&envK,1);rd(f,&envRot,1);if(et>=0)envT=T[et];else envK=0;
 vector<V>ce(na);O.resize(na);for(int i=0;i<na;i++){O[i]=i;ce[i]=(A[i].p[0]+A[i].p[1]+A[i].p[2])*(1/3.f);}B.reserve(na*2);build(0,na,ce);
 string md=v[2];int spp=atoi(v[4]),mb=atoi(v[5]);FILE*g=fopen(v[3],"wb");
 if(md=="cam"){int w,h;V e,x,y,z;F tf;rd(f,&w,1);rd(f,&h,1);rd(f,&e,1);rd(f,&x,1);rd(f,&y,1);rd(f,&z,1);rd(f,&tf,1);vector<float>o((size_t)w*h*10);
 #pragma omp parallel for schedule(dynamic,4)
 for(int j=0;j<h;j++){R r(j*7919+1);unsigned rs=j*31+7;for(int i=0;i<w;i++){V C(0),a(0),n(0);F dd=0;for(int s=0;s<spp;s++){F X=((i+r())/w*2-1)*tf*w/h,Y=(1-(j+r())/h*2)*tf;V fa,fn;F fd=0;V k=radiance(e,norm(x*X+y*Y+z),r,mb,rs,&fa,&fn,&fd);dd+=min(fd,300.f);F l=mx(k);if(l>12)k=k*(12/l);C=C+k;a=a+fa;n=n+fn;}float*q=&o[10*((size_t)j*w+i)];F k=1.f/spp;q[9]=dd*k;q[0]=C.x*k;q[1]=C.y*k;q[2]=C.z*k;q[3]=a.x*k;q[4]=a.y*k;q[5]=a.z*k;q[6]=n.x*k;q[7]=n.y*k;q[8]=n.z*k;}}
 fwrite(o.data(),4,o.size(),g);}
 else{// lm: n nokta (konum, normal) -> irradyans/pi ; ao modu: yalnız gök görünürlüğü
 int n;rd(f,&n,1);vector<float>q(6*(size_t)n);rd(f,q.data(),q.size());vector<float>o(7*(size_t)n);F amax=c>6?atof(v[6]):1e29f;bool ao=md=="ao";
 #pragma omp parallel for schedule(dynamic,256)
 for(int i=0;i<n;i++){R r(i*2654435761u+11);unsigned rs=i*13+5;V p(q[6*i],q[6*i+1],q[6*i+2]),N=norm(V(q[6*i+3],q[6*i+4],q[6*i+5]));V C(0);F oc=0;if(ao){for(int s=0;s<spp;s++){V d=cosd(N,(s+r())/spp,r());Hit h;if(trace(p+N*3e-3f,d,h,amax,false,rs))oc+=1-powf(h.t/amax,.7f);}o[7*i]=o[7*i+1]=o[7*i+2]=1-oc/spp;o[7*i+3]=1;continue;}
  int back=0;V ds(0);for(int s=0;s<spp;s++){if(s%2==0)C=C+directL(p,N,r,rs,ds)*2.f;V d=cosd(N,(s+r())/spp,r());Hit h;V o2=p+N*3e-3f;if(trace(o2,d,h,1e29f,false,rs)){const Tri&t=A[h.id];V gn=cross(t.p[1]-t.p[0],t.p[2]-t.p[0]);if(dot(gn,d)>0&&!M[t.m].two){back++;continue;}}V k=radiance(o2,d,r,mb,rs);F l=mx(k);if(l>12)k=k*(12/l);C=C+k;ds=ds+d*((k.x+k.y+k.z)/6);}
  F k=1.f/spp;F*w=&o[7*(size_t)i];w[0]=C.x*k;w[1]=C.y*k;w[2]=C.z*k;w[3]=1-back*k;w[4]=ds.x*2*k;w[5]=ds.y*2*k;w[6]=ds.z*2*k;}
 fwrite(o.data(),4,o.size(),g);}
 fclose(g);return 0;}
