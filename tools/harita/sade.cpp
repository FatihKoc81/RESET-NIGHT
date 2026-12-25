// Yarı kenar çökertmeli sadeleştirme (QEM). Doku dikişi ve açık kenarı korur; köşe eklemez, yalnız dizinleri azaltır.
// sade giriş çıkış hedefÜçgen azamiHata ; giriş: int nv, ni; float pos[3*nv]; float onem[nv]; int idx[ni]
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <vector>
#include <queue>
#include <map>
#include <unordered_map>
#include <algorithm>
#include <array>
using namespace std;typedef double D;struct Q{D a[10]={0};void add(const Q&o){for(int i=0;i<10;i++)a[i]+=o.a[i];}D ev(const D*p)const{D x=p[0],y=p[1],z=p[2];return a[0]*x*x+2*a[1]*x*y+2*a[2]*x*z+2*a[3]*x+a[4]*y*y+2*a[5]*y*z+2*a[6]*y+a[7]*z*z+2*a[8]*z+a[9];}};
static Q pl(D a,D b,D c,D d,D w){Q q;D v[4]={a,b,c,d};int k=0;for(int i=0;i<4;i++)for(int j=i;j<4;j++)q.a[k++]=v[i]*v[j]*w;return q;}
int main(int c,char**v){FILE*f=fopen(v[1],"rb");int nv,ni;fread(&nv,4,1,f);fread(&ni,4,1,f);vector<float>P(3*nv),W(nv);vector<int>I(ni);fread(P.data(),4,3*nv,f);fread(W.data(),4,nv,f);fread(I.data(),4,ni,f);fclose(f);int target=atoi(v[3]);D maxe=atof(v[4]);
 map<array<float,3>,int>mp;vector<int>pid(nv);vector<array<D,3>>X;for(int i=0;i<nv;i++){array<float,3>k={P[3*i],P[3*i+1],P[3*i+2]};auto it=mp.find(k);if(it==mp.end()){mp[k]=X.size();pid[i]=X.size();X.push_back({k[0],k[1],k[2]});}else pid[i]=it->second;}
 int np=X.size(),nt=ni/3;vector<float>imp(np,1);for(int i=0;i<nv;i++)imp[pid[i]]=max(imp[pid[i]],W[i]);vector<array<int,3>>T(nt);vector<char>al(nt,1);vector<vector<int>>inc(np);int live=0;
 for(int t=0;t<nt;t++){T[t]={I[3*t],I[3*t+1],I[3*t+2]};int a=pid[T[t][0]],b=pid[T[t][1]],d=pid[T[t][2]];if(a==b||b==d||a==d){al[t]=0;continue;}live++;inc[a].push_back(t);inc[b].push_back(t);inc[d].push_back(t);}
 vector<Q>q(np);auto nrm=[&](int a,int b,int d,D*n){D u[3],w[3];for(int k=0;k<3;k++){u[k]=X[b][k]-X[a][k];w[k]=X[d][k]-X[a][k];}n[0]=u[1]*w[2]-u[2]*w[1];n[1]=u[2]*w[0]-u[0]*w[2];n[2]=u[0]*w[1]-u[1]*w[0];return sqrt(n[0]*n[0]+n[1]*n[1]+n[2]*n[2]);};
 map<pair<int,int>,int>ec,wc;for(int t=0;t<nt;t++)if(al[t])for(int k=0;k<3;k++){int a=pid[T[t][k]],b=pid[T[t][(k+1)%3]];ec[{min(a,b),max(a,b)}]++;int x=T[t][k],y=T[t][(k+1)%3];wc[{min(x,y),max(x,y)}]++;}
 vector<char>bord(np,0),seam(np,0);for(int t=0;t<nt;t++)if(al[t]){int p[3]={pid[T[t][0]],pid[T[t][1]],pid[T[t][2]]};D n[3],l=nrm(p[0],p[1],p[2],n);if(l<1e-20)continue;for(int k=0;k<3;k++)n[k]/=l;D d=-(n[0]*X[p[0]][0]+n[1]*X[p[0]][1]+n[2]*X[p[0]][2]);Q a=pl(n[0],n[1],n[2],d,l*.5);for(int k=0;k<3;k++)q[p[k]].add(a);
  for(int k=0;k<3;k++){int x=p[k],y=p[(k+1)%3];bool b=ec[{min(x,y),max(x,y)}]==1;int wx=T[t][k],wy=T[t][(k+1)%3];bool s=!b&&wc[{min(wx,wy),max(wx,wy)}]==1;if(b||s){D e[3]={X[y][0]-X[x][0],X[y][1]-X[x][1],X[y][2]-X[x][2]},L=sqrt(e[0]*e[0]+e[1]*e[1]+e[2]*e[2])+1e-30;D m[3]={(e[1]*n[2]-e[2]*n[1])/L,(e[2]*n[0]-e[0]*n[2])/L,(e[0]*n[1]-e[1]*n[0])/L};Q g=pl(m[0],m[1],m[2],-(m[0]*X[x][0]+m[1]*X[x][1]+m[2]*X[x][2]),L*L*(b?8:1.5));q[x].add(g);q[y].add(g);if(b)bord[x]=bord[y]=1;else seam[x]=seam[y]=1;}}}
 vector<int>ver(np,0);struct E{D c;int u,v,s;bool operator<(const E&o)const{return c>o.c;}};priority_queue<E>pq;
 auto cost=[&](int u,int w){Q s=q[u];s.add(q[w]);D e=fabs(s.ev(X[w].data()));D d=0;for(int k=0;k<3;k++)d+=(X[u][k]-X[w][k])*(X[u][k]-X[w][k]);return (e+d*1e-9)*imp[u]*imp[u];};
 auto push=[&](int u){vector<int>nb;for(int t:inc[u])if(al[t])for(int k=0;k<3;k++){int x=pid[T[t][k]];if(x!=u)nb.push_back(x);}sort(nb.begin(),nb.end());nb.erase(unique(nb.begin(),nb.end()),nb.end());for(int x:nb){pq.push({cost(u,x),u,x,ver[u]+ver[x]});pq.push({cost(x,u),x,u,ver[u]+ver[x]});}};
 for(int i=0;i<np;i++){vector<int>nb;for(int t:inc[i])for(int k=0;k<3;k++){int x=pid[T[t][k]];if(x!=i)nb.push_back(x);}sort(nb.begin(),nb.end());nb.erase(unique(nb.begin(),nb.end()),nb.end());for(int x:nb)pq.push({cost(i,x),i,x,0});}
 vector<char>dead(np,0);D last=0;while(live>target&&!pq.empty()){E e=pq.top();pq.pop();int u=e.u,w=e.v;if(dead[u]||dead[w]||e.s!=ver[u]+ver[w])continue;if(e.c>maxe)break;
  int shared=0;map<int,int>wm;bool ok=true;for(int t:inc[u])if(al[t]){int ku=-1,kw=-1;for(int k=0;k<3;k++){if(pid[T[t][k]]==u)ku=k;if(pid[T[t][k]]==w)kw=k;}if(kw>=0){shared++;int a=T[t][ku],b=T[t][kw];auto it=wm.find(a);if(it==wm.end())wm[a]=b;else if(it->second!=b)ok=false;}}
  if(!ok||shared==0)continue;if(bord[u]&&(shared!=1||!bord[w]))continue;for(int t:inc[u])if(al[t])for(int k=0;k<3;k++)if(pid[T[t][k]]==u&&!wm.count(T[t][k]))ok=false;if(!ok)continue;
  // ortak komşu denetimi ve ters dönme
  for(int t:inc[u])if(al[t]){int p[3];bool h=false;for(int k=0;k<3;k++){p[k]=pid[T[t][k]];if(p[k]==w)h=true;}if(h)continue;D a[3],b[3],la=nrm(p[0],p[1],p[2],a);for(int k=0;k<3;k++)if(p[k]==u)p[k]=w;D lb=nrm(p[0],p[1],p[2],b);if(lb<1e-14||(a[0]*b[0]+a[1]*b[1]+a[2]*b[2])<.2*la*lb){ok=false;break;}}if(!ok)continue;
  last=e.c;for(int t:inc[u])if(al[t]){bool h=false;for(int k=0;k<3;k++)if(pid[T[t][k]]==w)h=true;if(h){al[t]=0;live--;continue;}for(int k=0;k<3;k++)if(pid[T[t][k]]==u)T[t][k]=wm[T[t][k]];inc[w].push_back(t);}
  dead[u]=1;q[w].add(q[u]);imp[w]=max(imp[w],imp[u]);if(bord[u])bord[w]=1;ver[w]++;inc[u].clear();{vector<int>z;for(int t:inc[w])if(al[t])z.push_back(t);inc[w]=z;}push(w);}
 vector<int>O;for(int t=0;t<nt;t++)if(al[t])for(int k=0;k<3;k++)O.push_back(T[t][k]);f=fopen(v[2],"wb");int n=O.size();fwrite(&n,4,1,f);fwrite(O.data(),4,n,f);fclose(f);fprintf(stderr,"%d -> %d hata %g\n",nt,n/3,last);}
