// 2B akışkan benzetimi: alev (sıcaklık) -> kareler. g++ -O3 -march=native -fopenmp ates.cpp -o ates
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <vector>
#include <algorithm>
#include <random>
using namespace std; typedef float F; const int W=192,H=256; typedef vector<F> G;
#define I(x,y) ((y)*W+(x))
static F sam(const G&g,F x,F y){x=max(0.f,min(W-1.001f,x));y=max(0.f,min(H-1.001f,y));int i=x,j=y;F u=x-i,v=y-j;return (g[I(i,j)]*(1-u)+g[I(i+1,j)]*u)*(1-v)+(g[I(i,j+1)]*(1-u)+g[I(i+1,j+1)]*u)*v;}
int main(int c,char**a){int kare=atoi(a[2]),alt=atoi(a[3]);F gen=atof(a[4]),kald=atof(a[5]),sog=atof(a[6]);mt19937 r(atoi(a[7]));uniform_real_distribution<F>R(0,1);G u(W*H),v(W*H),t(W*H),s(W*H),p(W*H),d(W*H),w(W*H),n(W*H);FILE*f=fopen(a[1],"wb");F ph[6];for(F&x:ph)x=R(r)*6.28;
 for(int k=-70;k<kare;k++){for(int q=0;q<alt;q++){F T=(k*alt+q)*.03f;
  for(int y=2;y<16;y++)for(int x=0;x<W;x++){F X=(x-W/2)/(gen*W/2);F m=exp(-X*X*2.2f)*(1-fabsf(y-8)/8.f);F no=.62f+.38f*sin(X*5+T*2.1f+ph[0])*sin(X*11-T*3.3f+ph[1])+.25f*sin(T*5.1f+ph[2]+X*3);m*=max(0.f,no);int i=I(x,y);t[i]=max(t[i],min(1.f,m*1.25f));s[i]=max(s[i],m);v[i]+=m*.35f;}
  #pragma omp parallel for
  for(int i=0;i<W*H;i++){v[i]+=t[i]*kald;}
  // girdap güçlendirme
  #pragma omp parallel for
  for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++)w[I(x,y)]=(v[I(x+1,y)]-v[I(x-1,y)]-u[I(x,y+1)]+u[I(x,y-1)])*.5f;
  #pragma omp parallel for
  for(int y=2;y<H-2;y++)for(int x=2;x<W-2;x++){F gx=(fabsf(w[I(x+1,y)])-fabsf(w[I(x-1,y)]))*.5f,gy=(fabsf(w[I(x,y+1)])-fabsf(w[I(x,y-1)]))*.5f,l=sqrtf(gx*gx+gy*gy)+1e-5f;gx/=l;gy/=l;u[I(x,y)]+=gy*w[I(x,y)]*.34f;v[I(x,y)]-=gx*w[I(x,y)]*.34f;}
  // basınç
  #pragma omp parallel for
  for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++)d[I(x,y)]=(u[I(x+1,y)]-u[I(x-1,y)]+v[I(x,y+1)]-v[I(x,y-1)])*.5f;
  for(int it=0;it<46;it++){for(int renk=0;renk<2;renk++){
   #pragma omp parallel for
   for(int y=1;y<H-1;y++)for(int x=1+((y+renk)&1);x<W-1;x+=2)p[I(x,y)]+=1.6f*((p[I(x+1,y)]+p[I(x-1,y)]+p[I(x,y+1)]+p[I(x,y-1)]-d[I(x,y)]*4)*.25f-p[I(x,y)]);}}
  #pragma omp parallel for
  for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++){u[I(x,y)]-=(p[I(x+1,y)]-p[I(x-1,y)])*.125f*1.f;v[I(x,y)]-=(p[I(x,y+1)]-p[I(x,y-1)])*.125f;}
  for(G*g:{&u,&v,&t,&s}){
   #pragma omp parallel for
   for(int y=0;y<H;y++)for(int x=0;x<W;x++)n[I(x,y)]=sam(*g,x-u[I(x,y)],y-v[I(x,y)]);
   g->swap(n);}
  #pragma omp parallel for
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=I(x,y);F T0=t[i];t[i]=max(0.f,T0-sog*(.35f+.65f*T0));s[i]*=.996f;u[i]*=.994f;v[i]*=.994f;}
 }
 if(k>=0){fwrite(t.data(),4,W*H,f);fwrite(s.data(),4,W*H,f);}}fclose(f);return 0;}
