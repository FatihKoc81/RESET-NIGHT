// ışık haritası yardımcısı: "ras" üçgen->teksel konum/normal ; "suz" gürültü süzme + kenar taşırma. g++ -O3 -march=native -fopenmp lm.cpp -o lm
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <vector>
#include <algorithm>
#include <string>
using namespace std; typedef float F;
template<class Q>static void rd(FILE*f,Q*p,size_t n){if(fread(p,sizeof(Q),n,f)!=n){fprintf(stderr,"eksik\n");exit(1);}}
int main(int c,char**v){string m=v[1];FILE*f=fopen(v[2],"rb"),*g=fopen(v[3],"wb");
 if(m=="ras"){int W,H,n;rd(f,&W,1);rd(f,&H,1);rd(f,&n,1);vector<F>t(25*(size_t)n);rd(f,t.data(),t.size());size_t S=(size_t)W*H;vector<F>o(6*S,0),best(S,1e9f);vector<int>id(S,-1);
  for(int i=0;i<n;i++){F*q=&t[25*(size_t)i],*u=q+18;F x0=min(u[0],min(u[2],u[4]))-1,x1=max(u[0],max(u[2],u[4]))+1,y0=min(u[1],min(u[3],u[5]))-1,y1=max(u[1],max(u[3],u[5]))+1;F D=(u[2]-u[0])*(u[5]-u[1])-(u[3]-u[1])*(u[4]-u[0]);if(fabsf(D)<1e-9f)continue;
   for(int y=max(0,(int)floorf(y0));y<=min(H-1,(int)y1);y++)for(int x=max(0,(int)floorf(x0));x<=min(W-1,(int)x1);x++){F X=x+.5f,Y=y+.5f;F b=((X-u[0])*(u[5]-u[1])-(Y-u[1])*(u[4]-u[0]))/D,k=((u[2]-u[0])*(Y-u[1])-(u[3]-u[1])*(X-u[0]))/D,a=1-b-k;F dist=0;
     if(a<0||b<0||k<0){ // en yakın nokta
       F bd=1e9f,B=0,K=0;for(int e=0;e<3;e++){int p=e,r=(e+1)%3;F ex=u[2*r]-u[2*p],ey=u[2*r+1]-u[2*p+1],L=ex*ex+ey*ey;F s=L>0?((X-u[2*p])*ex+(Y-u[2*p+1])*ey)/L:0;s=max(0.f,min(1.f,s));F dx=u[2*p]+ex*s-X,dy=u[2*p+1]+ey*s-Y,d=dx*dx+dy*dy;if(d<bd){bd=d;F w[3]={0,0,0};w[p]=1-s;w[r]=s;B=w[1];K=w[2];}}
       if(bd>1.0f)continue;dist=sqrtf(bd);b=B;k=K;a=1-b-k;}
     size_t z=(size_t)y*W+x;if(dist>=best[z])continue;best[z]=dist;id[z]=((int*)q)[24];for(int j=0;j<3;j++){o[6*z+j]=q[j]*a+q[3+j]*b+q[6+j]*k;o[6*z+3+j]=q[9+j]*a+q[12+j]*b+q[15+j]*k;}}}
  fwrite(o.data(),4,o.size(),g);fwrite(id.data(),4,id.size(),g);}
 else{int W,H;rd(f,&W,1);rd(f,&H,1);size_t S=(size_t)W*H;vector<F>p(6*S),c7(7*S);vector<int>id(S);rd(f,p.data(),p.size());rd(f,id.data(),S);rd(f,c7.data(),c7.size());int it=atoi(v[4]);vector<char>ok(S,0);
  for(size_t i=0;i<S;i++)ok[i]=id[i]>=0&&c7[7*i+3]>.75f;const F K[5]={1/16.f,1/4.f,3/8.f,1/4.f,1/16.f};
  for(int k=0;k<it;k++){int st=1<<k;vector<F>o(c7);
   #pragma omp parallel for schedule(dynamic,8)
   for(int y=0;y<H;y++)for(int x=0;x<W;x++){size_t i=(size_t)y*W+x;if(!ok[i])continue;F s[7]={},w=0;F L0=c7[7*i]+c7[7*i+1]+c7[7*i+2];for(int dy=-2;dy<=2;dy++)for(int dx=-2;dx<=2;dx++){int X=x+dx*st,Y=y+dy*st;if(X<0||Y<0||X>=W||Y>=H)continue;size_t j=(size_t)Y*W+X;if(!ok[j]||id[j]!=id[i])continue;F nn=p[6*i+3]*p[6*j+3]+p[6*i+4]*p[6*j+4]+p[6*i+5]*p[6*j+5];F L=c7[7*j]+c7[7*j+1]+c7[7*j+2];F q=K[dy+2]*K[dx+2]*expf(-(1-nn)*8-fabsf(L-L0)/(.02f+.55f*L0/(1<<k)+.0f));for(int e=0;e<7;e++)s[e]+=q*c7[7*j+e];w+=q;}for(int e=0;e<7;e++)o[7*i+e]=s[e]/w;}c7.swap(o);}
  // geçersizleri komşudan doldur, sonra boşluğa taşır
  for(int k=0;k<24;k++){vector<char>n2(ok);vector<F>o(c7);bool any=false;
   #pragma omp parallel for schedule(static) reduction(||:any)
   for(int y=0;y<H;y++)for(int x=0;x<W;x++){size_t i=(size_t)y*W+x;if(ok[i])continue;if(id[i]<0&&k>5)continue;F s[7]={};int w=0;for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int X=x+dx,Y=y+dy;if(X<0||Y<0||X>=W||Y>=H)continue;size_t j=(size_t)Y*W+X;if(!ok[j]||(id[i]>=0&&id[j]!=id[i]))continue;for(int e=0;e<7;e++)s[e]+=c7[7*j+e];w++;}if(w){for(int e=0;e<7;e++)o[7*i+e]=s[e]/w;n2[i]=1;any=true;}}ok.swap(n2);c7.swap(o);if(!any)break;}
  for(size_t i=0;i<S;i++)if(!ok[i])for(int e=0;e<7;e++)c7[7*i+e]=0;fwrite(c7.data(),4,c7.size(),g);}
 fclose(g);return 0;}
