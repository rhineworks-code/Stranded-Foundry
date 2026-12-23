// Bergkranz um die Absturzstelle: Gratrauschen, Talöffnung, Tropfen-Erosion. gcc -O3 -march=native -ffast-math berge.c -lm -o berge
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#define N 2048
#define CELL 1.0f            // Einheiten je Zelle
static float H[N*N], F[N*N], D[N*N], T[N*N]; static int M=N;
static unsigned long long rs=88172645463325252ULL;
static inline float rnd(){rs^=rs<<13;rs^=rs>>7;rs^=rs<<17;return (rs>>40)/(float)(1<<24);}
static inline float hsh(int x,int y,int s){unsigned h=x*374761393u+y*668265263u+s*2147483647u;h=(h^(h>>13))*1274126177u;h^=h>>16;return (h&0xffffff)/(float)0x1000000;}
static float vn(float x,float y,int s,float*dx,float*dy){ // Gradientenrauschen
  int ix=floorf(x),iy=floorf(y);float fx=x-ix,fy=y-iy;float v[4];
  for(int k=0;k<4;k++){int a=k&1,b=k>>1;float an=hsh(ix+a,iy+b,s)*6.2831853f;v[k]=cosf(an)*(fx-a)+sinf(an)*(fy-b);}
  float u=fx*fx*fx*(fx*(fx*6-15)+10),w=fy*fy*fy*(fy*(fy*6-15)+10);
  float r=v[0]+(v[1]-v[0])*u;float q=v[2]+(v[3]-v[2])*u;return (r+(q-r)*w)*1.5f;}
static float fbm(float x,float y,int o,int s){float a=.5,r=0;for(int i=0;i<o;i++){r+=a*vn(x,y,s+i,0,0);x=x*2.03f+7;y=y*2.03f+3;a*=.5f;}return r;}
static float ridge(float x,float y,int o,int s){float a=.55,r=0,w=1;for(int i=0;i<o;i++){float n=1-fabsf(vn(x,y,s+i,0,0)*1.25f);n*=n;n*=w;w=fminf(fmaxf(n*1.8f,0),1);r+=a*n;x=x*2.07f+11;y=y*2.07f+5;a*=.47f;}return r;}
static float ss(float a,float b,float x){x=(x-a)/(b-a);x=x<0?0:x>1?1:x;return x*x*(3-2*x);}
static void grad(float x,float y,float*h,float*gx,float*gy){int ix=x,iy=y;float u=x-ix,v=y-iy;float a=H[iy*M+ix],b=H[iy*M+ix+1],c=H[(iy+1)*M+ix],d=H[(iy+1)*M+ix+1];
  *gx=(b-a)*(1-v)+(d-c)*v;*gy=(c-a)*(1-u)+(d-b)*u;*h=a*(1-u)*(1-v)+b*u*(1-v)+c*(1-u)*v+d*u*v;}
// Tropfen-Erosion
static void erosion(int drops,int R,float str){float ws=0;static float br[49];for(int a=-R;a<=R;a++)for(int b=-R;b<=R;b++){float q=fmaxf(0,R-sqrtf(a*a+b*b));br[(a+R)*7+b+R]=q;ws+=q;}for(int k=0;k<49;k++)br[k]/=ws;
  for(int n=0;n<drops;n++){float x=rnd()*(M-12)+6,y=rnd()*(M-12)+6,dx=0,dy=0,sp=1,w=1,sed=0;
    {float qx=(x-M/2)*N/M,qy=(y-M/2)*N/M;if(qx*qx+qy*qy<100*100)continue;}
    for(int l=0;l<70;l++){int ix=x,iy=y;float u=x-ix,v=y-iy,h,gx,gy;grad(x,y,&h,&gx,&gy);
      dx=dx*.06f-gx*.94f;dy=dy*.06f-gy*.94f;float L=sqrtf(dx*dx+dy*dy);if(L<1e-6f)break;dx/=L;dy/=L;
      float nx=x+dx,ny=y+dy;if(nx<5||ny<5||nx>M-6||ny>M-6)break;float h2,a,b;grad(nx,ny,&h2,&a,&b);float dh=h2-h;if(h<4.f)break;
      F[iy*M+ix]+=w; float cap=fmaxf(-dh*sp*w*3.4f*str,.01f);
      if(sed>cap||dh>0){float dep=dh>0?fminf(dh*.6f,sed*.5f):(sed-cap)*.07f;sed-=dep;H[iy*M+ix]+=dep*(1-u)*(1-v);H[iy*M+ix+1]+=dep*u*(1-v);H[(iy+1)*M+ix]+=dep*(1-u)*v;H[(iy+1)*M+ix+1]+=dep*u*v;D[iy*M+ix]+=dep;}
      else{float er=fminf((cap-sed)*.30f,-dh);for(int q=0;q<49;q++){int ax=ix+q/7-R,ay=iy+q%7-R;H[ay*M+ax]-=er*br[q];}sed+=er;}
      sp=sqrtf(fmaxf(sp*sp-dh*4.f,0));if(sp>9)sp=9;w*=.985f;x=nx;y=ny;}
  }
}
// Hangrutschung: zu steile Hänge geben nach, harter Fels hält mehr
static void thermisch(int it,float cell){for(int n=0;n<it;n++){memset(D,0,sizeof(float)*M*M);
  for(int j=1;j<M-1;j++)for(int i=1;i<M-1;i++){float h=H[j*M+i];if(h<4)continue;float x=i*cell,y=j*cell;
    static float K[N*N];static int km=0;if(km!=M){for(int b=0;b<M;b++)for(int a=0;a<M;a++)K[b*M+a]=.80f+1.0f*fmaxf(0,fbm(a*cell/75,b*cell/75,3,90)+.18f);km=M;}
    float t=K[j*M+i]*cell*.5f;float s=0,mx=0;int o[4]={-1,1,-M,M};float q[4];for(int k=0;k<4;k++){q[k]=h-H[j*M+i+o[k]]*1.f-t*2;if(q[k]>0){s+=q[k];if(q[k]>mx)mx=q[k];}else q[k]=0;}
    if(s>0){float mv=mx*.28f;D[j*M+i]-=mv;for(int k=0;k<4;k++)D[j*M+i+o[k]]+=mv*q[k]/s;}}
  for(int k=0;k<M*M;k++)H[k]+=D[k];}}
int main(){
  for(int j=0;j<N;j++)for(int i=0;i<N;i++){
    float x=(i-N/2)*CELL,y=(j-N/2)*CELL;float wx=x+70*fbm(x/260,y/260,4,50),wy=y+70*fbm(x/260+9,y/260+4,4,60);
    float d=sqrtf(wx*wx+wy*wy);float an=atan2f(wy,wx);
    float tal=expf(-powf((fabsf(fabsf(an)-3.14159f))/.42f,2))*.80f+expf(-powf((an-.55f)/.34f,2))*.62f;   // Talöffnungen: Anflugschneise und gegenüber
    float ramp=ss(105,430,d),fern=ss(380,900,d);
    float r=ridge(wx/430,wy/430,8,1);
    float big=.55f+.75f*fbm(x/600+3,y/600,3,80);
    float h=ramp*(powf(r,1.4f)*235.f*big+18*fbm(x/90,y/90,4,20))*(1-tal*(1-.45f*fern))+ss(34,190,d)*(7.0f+13.f*fbm(x/115,y/115,5,30));
    h*=1+.25f*fern; H[j*N+i]=h;
  }
  // grob (2 Einheiten) kräftig auswaschen, dann fein
  M=N/2;for(int j=0;j<M;j++)for(int i=0;i<M;i++)T[j*M+i]=(H[2*j*N+2*i]+H[2*j*N+2*i+1]+H[(2*j+1)*N+2*i]+H[(2*j+1)*N+2*i+1])*.25f*.5f;
  memcpy(H,T,sizeof(float)*M*M);erosion(700000,3,.55f);thermisch(120,2.f);
  memcpy(T,H,sizeof(float)*M*M);M=N;
  for(int j=0;j<N;j++)for(int i=0;i<N;i++){float x=(i-.5f)*.5f,y=(j-.5f)*.5f;x=fminf(fmaxf(x,1),N/2-3);y=fminf(fmaxf(y,1),N/2-3);int ix=x,iy=y;float u=x-ix,v=y-iy;
    float r[4];for(int q=0;q<4;q++){float p[4];for(int k=0;k<4;k++)p[k]=T[(iy-1+q)*(N/2)+ix-1+k];r[q]=p[1]+.5f*u*(p[2]-p[0]+u*(2*p[0]-5*p[1]+4*p[2]-p[3]+u*(3*(p[1]-p[2])+p[3]-p[0])));}
    float h=r[1]+.5f*v*(r[2]-r[0]+v*(2*r[0]-5*r[1]+4*r[2]-r[3]+v*(3*(r[1]-r[2])+r[3]-r[0])));
    float wx=(i-N/2)*CELL,wy=(j-N/2)*CELL;float d=sqrtf(wx*wx+wy*wy);
    H[j*N+i]=h*2+ss(20,90,h*2)*ss(100,200,d)*7.f*(ridge(wx/46,wy/46,5,33)-.45f);}
  memset(F,0,sizeof F);memset(D,0,sizeof D);thermisch(40,1.f);erosion(1500000,3,.45f);thermisch(25,1.f);
  FILE*f=fopen("berge.raw","wb");fwrite(H,4,N*N,f);fwrite(F,4,N*N,f);fwrite(D,4,N*N,f);fclose(f);
  float mx=0;for(int i=0;i<N*N;i++)if(H[i]>mx)mx=H[i];printf("max %f\n",mx);return 0;}
