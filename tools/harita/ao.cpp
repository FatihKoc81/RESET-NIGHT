// Köşe başına kapanma (AO): ao girdi çıktı ışın uzaklık. Girdi: int nv,nt; float P[3nv],N[3nv]; int I[3nt]. Çıktı float[nv]
#include <cstdio>
#include <cmath>
#include <vector>
#include <algorithm>
#include <thread>
#include <random>
using namespace std; typedef float F;
struct V{F x,y,z;}; static V op(V a,V b){return{a.x-b.x,a.y-b.y,a.z-b.z};} static V ad(V a,V b,F k){return{a.x+b.x*k,a.y+b.y*k,a.z+b.z*k};}
static F dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} static V cr(V a,V b){return{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};} static V nm(V a){F l=sqrtf(dot(a,a))+1e-20f;return{a.x/l,a.y/l,a.z/l};}
vector<V>P,N;vector<int>I,O;struct Nd{V lo,hi;int l,r,s,n;};vector<Nd>B;
static F ax(V a,int k){return k==0?a.x:k==1?a.y:a.z;}
int kur(int s,int e){Nd q;q.lo={1e9,1e9,1e9};q.hi={-1e9,-1e9,-1e9};for(int i=s;i<e;i++)for(int k=0;k<3;k++){V p=P[I[O[i]*3+k]];q.lo={min(q.lo.x,p.x),min(q.lo.y,p.y),min(q.lo.z,p.z)};q.hi={max(q.hi.x,p.x),max(q.hi.y,p.y),max(q.hi.z,p.z)};}
 q.s=s;q.n=e-s;q.l=q.r=-1;int id=B.size();B.push_back(q);if(e-s>4){V d=op(q.hi,q.lo);int k=d.x>d.y&&d.x>d.z?0:d.y>d.z?1:2;int m=(s+e)/2;nth_element(O.begin()+s,O.begin()+m,O.begin()+e,[&](int a,int b){auto c=[&](int t){return ax(P[I[t*3]],k)+ax(P[I[t*3+1]],k)+ax(P[I[t*3+2]],k);};return c(a)<c(b);});int l=kur(s,m),r=kur(m,e);B[id].l=l;B[id].r=r;}return id;}
static F vur(V o,V d,F mx){int st[64],n=0;st[n++]=0;V iv={1/d.x,1/d.y,1/d.z};while(n){const Nd&q=B[st[--n]];F a=0,b=mx;for(int k=0;k<3;k++){F t0=(ax(q.lo,k)-ax(o,k))*ax(iv,k),t1=(ax(q.hi,k)-ax(o,k))*ax(iv,k);if(t0>t1)swap(t0,t1);a=max(a,t0);b=min(b,t1);}if(a>b)continue;
 if(q.l<0){for(int i=q.s;i<q.s+q.n;i++){int*t=&I[O[i]*3];V e1=op(P[t[1]],P[t[0]]),e2=op(P[t[2]],P[t[0]]),p=cr(d,e2);F D=dot(e1,p);if(fabsf(D)<1e-14f)continue;F id=1/D;V s=op(o,P[t[0]]);F u=dot(s,p)*id;if(u<0||u>1)continue;V w=cr(s,e1);F v=dot(d,w)*id;if(v<0||u+v>1)continue;F h=dot(e2,w)*id;if(h>1e-4f&&h<mx)mx=h;}}else{st[n++]=q.l;st[n++]=q.r;}}return mx;}
int main(int c,char**v){FILE*f=fopen(v[1],"rb");int nv,nt;if(fread(&nv,4,1,f)!=1||fread(&nt,4,1,f)!=1)return 1;P.resize(nv);N.resize(nv);I.resize(3*nt);size_t z=fread(P.data(),12,nv,f)+fread(N.data(),12,nv,f)+fread(I.data(),12,nt,f);if(z!=(size_t)(2*nv+nt))return 2;fclose(f);
 int K=atoi(v[3]);F R=atof(v[4]);O.resize(nt);for(int i=0;i<nt;i++)O[i]=i;kur(0,nt);vector<F>r(nv);vector<thread>T;for(int t=0;t<4;t++)T.emplace_back([&,t]{mt19937 g(t+7);uniform_real_distribution<F>u(0,1);for(int i=t;i<nv;i+=4){V n=nm(N[i]);V a=fabsf(n.y)<.9f?V{0,1,0}:V{1,0,0};V x=nm(cr(a,n)),y=cr(n,x);F s=0;V o=ad(P[i],n,.0022f);for(int k=0;k<K;k++){F q=u(g),h=6.2831853f*u(g),e=sqrtf(q);V d=ad(ad(ad({0,0,0},x,e*cosf(h)),y,e*sinf(h)),n,sqrtf(1-q));F m=vur(o,nm(d),R);s+=m>=R?1.f:powf(m/R,.6f)*.85f;}r[i]=s/K;}});for(auto&t:T)t.join();
 f=fopen(v[2],"wb");fwrite(r.data(),4,nv,f);fclose(f);}
