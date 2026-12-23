/// The passes of the press, in Metal's own language. They are compiled when the app first needs one, so no build step has to know about them.
enum PressSource {
    static let text = #"""
#include <metal_stdlib>
using namespace metal;
constexpr sampler S(filter::linear, mip_filter::linear, address::clamp_to_edge, coord::normalized);
constexpr sampler SZ(filter::linear, mip_filter::linear, address::clamp_to_zero, coord::normalized);
constexpr sampler SR(filter::linear, mip_filter::linear, address::repeat, coord::normalized);
#define ARGS texture2d<float,access::write> o [[texture(0)]], array<texture2d<float>,12> t [[texture(1)]], constant float* b [[buffer(0)]], constant uint2& off [[buffer(1)]], constant uint& bn [[buffer(2)]], uint2 g0 [[thread_position_in_grid]]
static inline float h11(float p){p=fract(p*.1031);p*=p+33.33;p*=p+p;return fract(p);}
static inline float h21(float2 p){float3 q=fract(float3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
static inline float2 h22(float2 p){float3 q=fract(float3(p.xyx)*float3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.xx+q.yz)*q.zy);}
static inline float3 h23(float2 p){float3 q=fract(float3(p.xyx)*float3(.1031,.1030,.0973));q+=dot(q,q.yxz+33.33);return fract((q.xxy+q.yzz)*q.zyx);}
static inline float h31(float3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
static inline float3 h33(float3 p){p=fract(p*float3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.xxy+p.yxx)*p.zyx);}
static inline float vn(float2 p){float2 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6-15)+10);return mix(mix(h21(i),h21(i+float2(1,0)),f.x),mix(h21(i+float2(0,1)),h21(i+1),f.x),f.y);}
static inline float vn3(float3 p){float3 i=floor(p),f=fract(p);f=f*f*(3-2*f);
 return mix(mix(mix(h31(i),h31(i+float3(1,0,0)),f.x),mix(h31(i+float3(0,1,0)),h31(i+float3(1,1,0)),f.x),f.y),mix(mix(h31(i+float3(0,0,1)),h31(i+float3(1,0,1)),f.x),mix(h31(i+float3(0,1,1)),h31(i+float3(1,1,1)),f.x),f.y),f.z);}
static inline float fbm(float2 p,int n){float a=.5,s=0,m=0;float2x2 r=float2x2(.8,.6,-.6,.8);for(int i=0;i<n;i++){s+=a*vn(p);m+=a;p=r*p*2.03+17.3;a*=.5;}return s/m;}
static inline float fbm3(float3 p,int n){float a=.5,s=0,m=0;for(int i=0;i<n;i++){s+=a*vn3(p);m+=a;p=p.yzx*2.03+float3(17.3,3.1,9.7);a*=.5;}return s/m;}
static inline float ridge(float2 p,int n){float a=.5,s=0,m=0;float2x2 r=float2x2(.8,.6,-.6,.8);for(int i=0;i<n;i++){float v=1-abs(vn(p)*2-1);s+=a*v*v;m+=a;p=r*p*2.03+17.3;a*=.5;}return s/m;}
// cellular: x nearest, y second, zw id
static inline float4 cell(float2 p){float2 i=floor(p),f=fract(p);float d1=9,d2=9;float2 id=0;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){float2 c=float2(x,y);float2 r=c+h22(i+c)-f;float d=dot(r,r);if(d<d1){d2=d1;d1=d;id=i+c;}else if(d<d2)d2=d;}return float4(sqrt(d1),sqrt(d2),id);}
// distance to the nearest cell border
static inline float cellEdge(float2 p,thread float2& id){float2 i=floor(p),f=fract(p);float2 mr=0,mg=0;float md=9;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){float2 c=float2(x,y);float2 r=c+h22(i+c)-f;float d=dot(r,r);if(d<md){md=d;mr=r;mg=c;}}id=i+mg;md=9;for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){float2 c=mg+float2(x,y);float2 r=c+h22(i+c)-f;if(dot(mr-r,mr-r)>1e-5)md=min(md,dot(.5*(mr+r),normalize(r-mr)));}return md;}
static inline float seg(float2 p,float2 a,float2 b){float2 q=p-a,d=b-a;return length(q-d*saturate(dot(q,d)/max(dot(d,d),1e-6)));}
static inline float3 lin(float3 c){return pow(max(c,0),2.2);}
static inline float3 gam(float3 c){return pow(max(c,0),1/2.2);}
static inline float lum(float3 c){return dot(c,float3(.299,.587,.114));}
static inline float3 hexc(uint h){return float3((h>>16)&255,(h>>8)&255,h&255)/255.0;}
static inline float3 aces(float3 x){return saturate((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14));}
static inline float2 rot(float2 p,float a){float c=cos(a),s=sin(a);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
static inline float4 un(float4 c){return c.a>0?float4(c.rgb/c.a,c.a):c;}
static inline float3 screen3(float3 a,float3 b){return 1-(1-a)*(1-b);}
static inline float3 soft3(float3 a,float3 b){return select(2*a*b+a*a*(1-2*b),2*a*(1-b)+sqrt(a)*(2*b-1),b>.5);}
// What each region does to a champion. t0 = the splash, t1 = the cut-out (white is the champion). Output is premultiplied.
#define SW 1215.0
#define SH 717.0
static float4 cut(texture2d<float> s,texture2d<float> m,float2 u,float lod){ float a=m.sample(SZ,u,level(lod)).r; a=smoothstep(.34,.80,a); return float4(s.sample(S,u,level(lod)).rgb*a,a); }
static float cover(texture2d<float> m,float2 u,float lod){ return smoothstep(.34,.80,m.sample(SZ,u,level(lod)).r); }
// Freljord: moonlight, and a fire that burns below on the left (b: its place in splash pixels)
kernel void night(ARGS){
  uint2 g=g0+off; float2 q=(float2(g)+.5)*SW/float(o.get_width()), u=q/float2(SW,SH); float2 e=1/float2(SW,SH); float4 s=cut(t[0],t[1],u,0); if(s.a<=0){ o.write(float4(0),g); return; }
  const float3 WARM=float3(1.,.47,.13), COLD=float3(.052,.092,.205); float3 k=s.rgb/s.a; float l=lum(k); float fd=length((q-float2(b[0],b[1]))*float2(.75,.70)); float li=1/(1+pow(fd/270,2.0));
  float3 z=k*(COLD*(4.3-1.2*l)+WARM*li*1.35+.045); z*=.62+.75*l; float rl=saturate(s.a-cover(t[1],u+float2(-6,4)*e,2))*1.4+saturate(cover(t[1],u,3)-cover(t[1],u+float2(-16,12)*e,4.4))*.5; float rr=saturate(s.a-cover(t[1],u+float2(6,-5)*e,2));
  z+=WARM*rl*(.10+.62*l)*(.20+1.0*li)+float3(.30,.48,.95)*rr*.30*(.25+l); z+=k*k*WARM*li*.30; z=aces(z*1.95); z=mix(z,z*z*(3-2*z),.18); o.write(float4(saturate(z)*s.a,s.a),g);
}
// Freljord: somebody who has to stay outside
kernel void frost(ARGS){
  uint2 g=g0+off; float2 q=(float2(g)+.5)*SW/float(o.get_width()), u=q/float2(SW,SH); float2 e=1/float2(SW,SH); float4 s=cut(t[0],t[1],u,.6); if(s.a<=0){ o.write(float4(0),g); return; }
  float3 k=s.rgb/s.a; float l=lum(k); float wm=smoothstep(.22,.46,k.r-max(k.g,k.b)); float3 z=float3(l)*float3(.30,.47,.85)*.60+k*.09; float up=saturate(s.a-cover(t[1],u+float2(0,-7)*e,2.4)); z=mix(z,float3(.40,.52,.78)*.62,saturate(up*1.1)*(.4+.6*vn(q*.2))); float rl=saturate(s.a-cover(t[1],u+float2(9,4)*e,3)); z+=float3(1.,.47,.13)*rl*.10*(.3+l); z=mix(z,float3(.075,.125,.225),.16); z=mix(z,k*1.0,wm*.8);
  z=mix(z,float3(.050,.100,.205),.22); z=aces(z*1.35); o.write(float4(saturate(z)*s.a,s.a),g);
}
// ---- shared passes of the painted looks
static float cr(float x){ x=abs(x); return x<1?1.5*x*x*x-2.5*x*x+1:(x<2?-.5*x*x*x+2.5*x*x-4*x+2:0); }
static float3 cubic(texture2d<float> t,float2 u){ float2 sz=float2(t.get_width(),t.get_height()),p=u*sz-.5,f=fract(p),i=floor(p); float3 c=0; float ws=0; for(int y=-1;y<=2;y++)for(int x=-1;x<=2;x++){ float w=cr(x-f.x)*cr(y-f.y); c+=w*t.read(uint2(clamp(i+float2(x,y),float2(0),sz-1))).rgb; ws+=w; } return c/ws; }
// the champion alone, enlarged and a little crisper. b[0] = empty pixels around the splash, for borders
kernel void lift(ARGS){ uint2 g=g0+off; float2 sz=float2(o.get_width(),o.get_height()); float2 u=(float2(g)+.5-b[0])/(sz-2*b[0]); if(any(u<0)||any(u>1)){ o.write(float4(0),g); return; } float a=cover(t[1],u,0); if(a<=0){ o.write(float4(0),g); return; } float3 c=cubic(t[0],u); c+=(c-t[0].sample(S,u,level(1.6)).rgb)*.38; o.write(float4(saturate(c)*a,a),g); }
static float4 rd(texture2d<float> t,int2 q){int2 m=int2(t.get_width(),t.get_height())-1;return t.read(uint2(clamp(q,int2(0),m)));}
kernel void orient(ARGS){ // t0 cut-out -> rg = cos,sin of the doubled angle, b = strength
  int2 g=int2(g0+off); float3 T=0; const int R=7; for(int y=-R;y<=R;y++)for(int x=-R;x<=R;x++){ float w=exp(-float(x*x+y*y)/(R*R*.42)); int2 q=g+int2(x,y);
    #define GL(a,b) lum(rd(t[0],q+int2(a,b)).rgb)
    float gx=GL(1,-1)+2*GL(1,0)+GL(1,1)-GL(-1,-1)-2*GL(-1,0)-GL(-1,1), gy=GL(-1,1)+2*GL(0,1)+GL(1,1)-GL(-1,-1)-2*GL(0,-1)-GL(1,-1); T+=w*float3(gx*gx,gy*gy,gx*gy);}
  float d=sqrt(pow(T.x-T.y,2)+4*T.z*T.z); float an=.5*atan2(2*T.z,T.x-T.y)+1.5708; float s=(T.x+T.y)>1e-6?d/(T.x+T.y):0; o.write(float4(cos(2*an)*.5+.5,sin(2*an)*.5+.5,s,1),uint2(g));}
kernel void brush(ARGS){ // t0 cut-out, t1 orientation -> brushed colour, premultiplied; b[0] = how wide the brush is
  int2 g=int2(g0+off); float4 c0=rd(t[0],g); if(c0.a<=0){ o.write(float4(0),uint2(g)); return; }
  float RA=b[0]; float4 oo=rd(t[1],g); float an=.5*atan2(oo.g*2-1,oo.r*2-1); float A=oo.b; float a=RA*clamp(1+A,.1,2.0), bb=RA*clamp(1/(1+A),.1,2.0); float cs=cos(an),sn=sin(an);
  float4 m[8]; float3 s[8]; for(int k=0;k<8;k++){m[k]=0;s[k]=0;} int mx=int(ceil(max(a,bb)));
  for(int y=-mx;y<=mx;y++)for(int x=-mx;x<=mx;x++){ float2 v=float2((cs*x+sn*y)/a,(-sn*x+cs*y)/bb); float r2=dot(v,v); if(r2>1) continue; float4 q=rd(t[0],g+int2(x,y)); if(q.a<.02) continue; float3 c=q.rgb/q.a; float ge=exp(-3.0*r2)*q.a; float ph=atan2(v.y,v.x)/6.28318*8+8; for(int k=0;k<8;k++){ float dd=fract((ph-k)/8+.5)-.5; float w=ge*pow(max(0.,cos(dd*6.28318)),5.0); if(r2<1e-4) w=ge*.125; m[k]+=float4(c*w,w); s[k]+=c*c*w; } }
  float4 r=0; for(int k=0;k<8;k++){ if(m[k].w<=0) continue; float3 me=m[k].rgb/m[k].w; float3 va=abs(s[k]/m[k].w-me*me); float sg=va.r+va.g+va.b; float w=1/(1+pow(60*sg,4.0)); r+=float4(me*w,w);}
  float3 c=r.w>0?r.rgb/r.w:c0.rgb/c0.a; o.write(float4(c*c0.a,c0.a),uint2(g));}
kernel void contour(ARGS){ // t0 brushed cut-out, t1 orientation -> flowing ink lines in alpha
  int2 g=int2(g0+off); float4 oo=rd(t[1],g); float an=.5*atan2(oo.g*2-1,oo.r*2-1); float2 d=float2(cos(an),sin(an)), n=float2(-d.y,d.x); float acc=0,ws=0; const float sg=2.0, tau=.965; float2 sz=float2(t[0].get_width(),t[0].get_height());
  for(int k=-10;k<=10;k++){ float w1=exp(-k*k/40.); float2 b0_=float2(g)+d*k*1.2; float a=0,b2=0,wa=0,wb=0; for(int j=-8;j<=8;j++){ float2 q=b0_+n*j*sg*.45; float4 c=t[0].sample(S,(q+.5)/sz); float l=lum(c.rgb)+(1-c.a)*.9; float jj=j*.45; float w=exp(-jj*jj/2),v=exp(-jj*jj/(2*2.56)); a+=l*w;wa+=w;b2+=l*v;wb+=v;} float u=a/wa-tau*b2/wb; acc+=w1*u; ws+=w1; }
  acc/=ws; float e=acc>.002?1:1+tanh(70*(acc-.002)); o.write(float4(0,0,0,saturate(1-e)),uint2(g));}
// Ionia: mineral pigment with ink contours. t0 brushed, t1 lines; grain is laid in the screen's own scale
kernel void pigment(ARGS){
  uint2 g=g0+off; float2 p=float2(g)*.5; float4 c=t[0].read(g); float ln=t[1].read(g).a; if(c.a<=0&&ln<=0){ o.write(float4(0),g); return; }
  float3 k=c.rgb/max(c.a,.01); float L=lum(k); k=mix(float3(L),k,1.28); float q=pow(saturate(L),.72); float st=q*7+(vn(p*.12)-.5)*.3; q=mix(q,(floor(st)+smoothstep(.30,.70,fract(st)))/7,.55); k=k/max(L,.03)*q*1.02; k=saturate(k*float3(1.05,1.0,.92)+float3(.055,.040,.02)); k*=.93+.14*vn(p*1.3); k=mix(k,float3(.075,.045,.035),saturate(ln*1.10)*.80);
  float a=max(c.a,ln*step(.02,t[0].sample(S,(float2(g)+.5)/float2(o.get_width(),o.get_height()),level(2)).a)); o.write(float4(saturate(k)*a,a),g);
}
// ---- Shadow Isles: a glass plate from a studio that sees more than it should.
// t0 sitter (lifted), t1 spirit (lifted), t2 the painted backdrop, t3 the lantern; b: 0,1 size of the plate in points, 2,3,4 place and scale of the sitter,
// 5,6 the sitter's face in splash pixels, 7,8,9 place and scale of the spirit, 10 how strong it is, 11,12,13 foot and height of the lantern, 14 width over height of the backdrop, 15,16,17 its middle and how much of it is seen
static float ortho(float3 c){ return dot(c,float3(.16,.42,.42)); } // old plates hardly saw red
static float rbox(float2 p,float2 c,float2 h,float r){float2 d=abs(p-c)-h+r;return length(max(d,0))+min(max(d.x,d.y),0.)-r;}
static float4 stand(texture2d<float> t,float2 p,float2 org,float s,float lod){return t.sample(SZ,(p-org)/(s*float2(SW,SH)),level(lod));}
static float4 lens(texture2d<float> t,float2 p,float2 org,float s,float r,float lod){ float4 a=stand(t,p,org,s,lod); float w=1; for(int i=0;i<18;i++){ float q=i*2.39996; float k=sqrt((i+.5)/18.)*r; a+=stand(t,p+k*float2(cos(q),sin(q)),org,s,lod); w+=1; } return a/w; }
static float3 silver(float v){ v=saturate(v); float3 a=float3(.030,.028,.030),b=float3(.215,.205,.200),c=float3(.560,.545,.510),d=float3(.930,.910,.850); return v<.34?mix(a,b,v/.34):v<.7?mix(b,c,(v-.34)/.36):mix(c,d,(v-.7)/.3); }
kernel void spirit(ARGS){
  uint2 g=g0+off; float2 sz=float2(b[0],b[1]); float2 q=(float2(g)+.5)*sz.x/float(o.get_width()); float2 hs=sz*.5; float d=rbox(q,hs,hs-1,3); if(d>1){ o.write(float4(0),g); return; }
  float2 wv=(float2(fbm(q*.012,4),fbm(q*.012+9,4))-.5); float ed=-d; float em=ed+wv.x*46+wv.y*20-13; em-=22*smoothstep(.62,.8,fbm(q*.03+5,4))*smoothstep(70,0,ed); float img=smoothstep(-1.5,2.5,em);
  // the backdrop, out of focus and swirling towards the rim
  float2 r=(q-hs*float2(1,.84))/hs; float rr0=length(r); float2 uv=q/sz; float ba=b[14]*sz.y/sz.x; uv.x=(uv.x-.5)/max(ba,1.)*b[17]+b[15]; uv.y=(uv.y-.5)*b[17]+b[16]; float v=0; { float w=0; for(int i=-5;i<=5;i++){ float an=i*.012*rr0*rr0; float2 c2=uv-float2(b[15],b[16]); c2=rot(c2,an); float k=1.-abs(i)/7.; v+=ortho(t[2].sample(S,c2+float2(b[15],b[16]),level(.9+1.2*rr0*rr0)).rgb)*k; w+=k; } v/=w; } v=pow(v,.85)*.98+.04; v*=1.06-.42*dot(r,r);
  // the spirit: too bright, too soft, moved while the shutter was open
  { const float2 no=float2(b[7],b[8]); const float ns=b[9]; float3 acc=0; float ac=0; for(int k=0;k<9;k++){ float kk=(k-4)/4.0; float2 o2=float2(6*kk+2*sin(k*2.1),-8*kk*kk*sign(kk)-3*abs(kk)); float4 s=stand(t[1],q+o2,no,ns,2.2); acc+=s.rgb; ac+=s.a; } acc/=9; ac/=9; float gv=pow(ortho(acc),.85)*1.55+.05*ac; float eye=smoothstep(.20,.50,acc.r-max(acc.g,acc.b)); float wisp=.55+.75*fbm(float2(q.x*.010,q.y*.005+2)+wv*1.5,4); float a=ac*wisp*smoothstep(sz.y*.90,sz.y*.52,q.y)*b[10]; v=mix(v,gv*.95+.13,a*.80); v+=eye*.80*ac*b[10]; v+=.10*stand(t[1],q,no,ns,5.5).a*wisp*b[10]; }
  // the sitter, sharp at the eyes only
  { const float2 so=float2(b[2],b[3]); const float ss=b[4]; float2 fc=so+ss*float2(b[5],b[6]); float df=length((q-fc)*float2(1,.85)); float R=saturate((df-130)/420)*7; float4 s=lens(t[0],q,so,ss,R,R>.5?1.6:.2); if(s.a>.003){ float3 k=s.rgb/s.a; float l=ortho(k); l=pow(l,.80)*1.42+.02; l*=mix(1.,.74,smoothstep(sz.y*.38,sz.y*.88,q.y)); v=mix(v,l,smoothstep(.0,1.,s.a)*(1-.80*smoothstep(sz.y*.74,sz.y*.93,q.y))); } }
  // Thresh's lantern on the studio floor. Its glow is coloured in by hand, the only colour on the plate
  float glow=0; float3 tint=float3(.42,1.,.72); { float lh=b[13]; float2 lo=float2(b[11]-lh*.5,b[12]-lh); float2 u=(q-lo)/lh; float4 s=t[3].sample(SZ,u,level(.6)); float2 ce=float2(b[11],b[12]-lh*.42); float dl=length((q-ce)*float2(1,.86)); glow=.70*exp(-dl/(lh*.34))+.34*exp(-dl/(lh*1.05)); if(s.a>0){ float3 k=s.rgb/s.a; float gr=smoothstep(.06,.30,k.g-max(k.r,k.b*.9)); float l=pow(ortho(k),.72)*1.25+.05; v=mix(v,l,s.a); glow=mix(glow,max(glow*.30,gr*1.25),s.a); } }
  v+=glow*.34;
  { float2 z=(q-float2(sz.x*.24,sz.y*.075))/float2(sz.x*.26,sz.y*.070); v*=1-.66*exp(-dot(z,z)); z=(q-float2(sz.x*.36,sz.y*.86))/float2(sz.x*.46,sz.y*.15); v*=1-.52*exp(-dot(z,z)); }
  v=v*1.04; v+=.05*(fbm(q*1.6,3)-.5)+.045*(h21(floor(q*2.2))-.5);
  // chemistry: pour marks, comets, pinholes, a thumb print
  float pour=fbm(float2((q.x*.7+q.y*.7)*.006+wv.x*2,(q.x-q.y)*.05),4); v+=(pour-.5)*.10; { float2 cc=q/61.0; float2 id=floor(cc),h=h22(id+3); float2 f=(fract(cc)-.2-.6*h)*61; float on=step(.86,h21(id+7)); float co=exp(-dot(f,f)/2.2)+.5*exp(-f.x*f.x/2.0)*exp(-max(f.y,0.)/16)*step(0.,f.y); v+=on*co*.55; } v-=step(.9985,h21(floor(q*.9)+5))*.35;
  { float2 f=q-sz*float2(.93,.90); float rr=length(f*float2(1.15,.85)); float rid=sin(rr*1.35+3.2*sin(atan2(f.y,f.x)*1.0+rr*.03)+vn(f*.12)*3.0); v+=smoothstep(40,22,rr)*(rid*.5+.5)*.12; }
  float3 k=silver(v); k=mix(k,k*(.30+tint*1.05)+tint*glow*.10,saturate(glow*1.5));
  // tarnish: silver turning blue, green and gold at the rim
  float ta=exp(-max(em,0.)/52)*(.45+.9*fbm(q*.02+20,4)); float hue=em*.030+fbm(q*.012+4,4)*2.2; float3 ir=.5+.5*cos(6.28318*(hue*.42+float3(.02,.20,.42))); k=mix(k,k*.55+ir*float3(.20,.34,.32)*(.35+.9*lum(k)),saturate(ta)*.85); k=mix(k,k*float3(.90,1.03,1.0),.5);
  float3 glass=float3(.018,.020,.022)+.012*fbm(q*.05,3); k=mix(glass,k,img); float ln=smoothstep(2.4,.2,abs(em))*(.3+.7*vn(q*.2)); k+=ln*float3(.30,.32,.29)*.35;
  // the corner is broken
  { float2 f=q-float2(sz.x,24); float dd=dot(f,normalize(float2(-.52,.86)))-32+7*sin(q.x*.05)+4*(vn(q*.06)-.5)*3; float crk=smoothstep(1.4,.2,abs(dd)); float dd2=dot(q-float2(sz.x-94,0),normalize(float2(.80,.60)))-20+6*sin(q.y*.06); crk=max(crk,smoothstep(1.0,.2,abs(dd2))*step(dd,0.)*step(q.y,140)); k+=crk*float3(.62,.70,.66)*step(sz.x*.62,q.x)*smoothstep(300,150,q.y); }
  float gl=smoothstep(70,0,abs(q.x*.82+q.y*.56-250))*.5+smoothstep(22,0,abs(q.x*.82+q.y*.56-352))*.35; k+=gl*float3(.055,.062,.066); k+=smoothstep(3.0,.6,abs(d+1.6))*float3(.16,.19,.18); k+=(h21(float2(g)+.37)-.5)*.014;
  float a=smoothstep(1.,-.6,d); o.write(float4(saturate(k)*a,a),g);
}
// the champion as a print from such a plate. t0 the splash, t1 the cut-out
kernel void silverprint(ARGS){
  uint2 g=g0+off; float2 q=(float2(g)+.5)*SW/float(o.get_width()), u=q/float2(SW,SH); float4 s=cut(t[0],t[1],u,0); if(s.a<=0){ o.write(float4(0),g); return; }
  float3 k=s.rgb/s.a; float l=ortho(k); l=pow(l,.78)*1.46+.03; l+=.05*(h21(floor(q*2.2))-.5)+.05*(fbm(q*1.6,3)-.5); float3 c=silver(l); c=mix(c,c*float3(.86,1.05,.98),.6); float rl=saturate(s.a-cover(t[1],u+float2(-8,7)/float2(SW,SH),2.5)); c+=float3(.12,.62,.46)*rl*.30*(.3+l); o.write(float4(saturate(c)*s.a,s.a),g);
}
// ---- Star Guardian: a sticker. t0 = something with an outline; b: 0 white border in output pixels, 1 foil border on top of it (0 = none), 2 how much brighter, 3 the outline begins at this alpha
static float widen(texture2d<float> t,float2 q,float2 sz,float r,float a0){ float a=0; for(int k=1;k<=3;k++)for(int i=0;i<28;i++){ float an=i*.2244+k*.1; a=max(a,t.sample(SZ,(q+r*(k/3.)*float2(cos(an),sin(an)))/sz,level(1.0)).a);} a=max(a,t.sample(SZ,q/sz,level(1.0)).a); return smoothstep(a0-.10,a0+.10,a); }
static float3 foil(float2 p){ float t=dot(p,float2(.0042,.0031))+.10*sin(p.y*.03)+.25*fbm(p*.012,3); float3 r=.5+.5*cos(6.28318*(t*2.2+float3(0,.33,.67))); r=mix(float3(1),r,.52); float2 q=rot(p,.6)/7.; float sp=h21(floor(q)); r+=step(.86,sp)*.16*sin(6.28*(sp*9+t*8)); return r; }
kernel void sticker(ARGS){
  uint2 g=g0+off; float2 sz=float2(o.get_width(),o.get_height()),q=float2(g)+.5; float a0=b[3]; float4 s=t[0].sample(SZ,q/sz,level(0)); float a=smoothstep(a0,a0+.18,s.a); float w1=widen(t[0],q,sz,b[0],a0); float w2=b[1]>0?widen(t[0],q,sz,b[0]+b[1],a0):w1; if(max(w1,w2)<=0){ o.write(float4(0),g); return; }
  float3 c=float3(.985,.985,.99); if(b[1]>0){ float3 f=foil(q*.5); f*=.92+.08*vn(q*.3); c=mix(f,float3(.99),w1); }
  if(a>0){ float3 k=s.rgb/max(s.a,.01); float l=lum(k); k=mix(float3(l),k,1.+.24*b[2]); k=pow(saturate(k),1.-.22*b[2])*(1.+.05*b[2]); k=saturate(k+float3(.035,.02,.04)*b[2]); c=mix(c,k,a); }
  // the vinyl catches the window: a soft band across, a bright upper edge
  float ed=saturate(w2-widen(t[0],q+float2(1.6,2.2),sz,b[0]+b[1],a0)); c+=ed*.10; float2 u=q/sz; float gl=smoothstep(.10,.0,abs(u.x*.8+u.y*.6-.52)); c=mix(c,float3(1),gl*.055);
  float al=max(w1,w2); o.write(float4(saturate(c)*al,al),g);
}
// ---- Piltover: five inks thrown through stencils. b[0] = points for one output pixel
constant float3 INK=float3(.063,.160,.184),PET=float3(.114,.290,.322),TEA=float3(.247,.541,.525),ORA=float3(.790,.385,.172),GOL=float3(.910,.663,.247),CRE=float3(.965,.894,.722);
// every poster is printed in these five inks; a second and a third set hang in the shop for the other maps
static float3 dye(float3 c,float set){ if(set<.5) return c; const float3 A[6]={INK,PET,TEA,ORA,GOL,CRE};
  const float3 E[6]={float3(.090,.105,.255),float3(.215,.265,.530),float3(.470,.555,.790),float3(.870,.415,.345),float3(.960,.760,.520),float3(.975,.915,.800)};
  const float3 R[6]={float3(.120,.092,.085),float3(.285,.255,.215),float3(.520,.520,.420),float3(.700,.180,.125),float3(.900,.590,.220),float3(.955,.890,.755)};
  float3 k=0; float w=0; for(int i=0;i<6;i++){ float3 d=c-A[i]; float q=1/(pow(dot(d,d),1.6)+1e-6); k+=q*(set<1.5?E[i]:R[i]); w+=q; } return k/w; }
static float spat(float2 p){ float a=h21(floor(p*2.0)+3), b_=vn(p*1.15+9), c=vn(p*.55+31); return a*.30+b_*.42+c*.28; }
static float tone(texture2d<float> k,float2 u,float w){ float4 c=k.sample(SZ,u,level(1.2)),b1=k.sample(SZ,u,level(6.2)),b2=k.sample(SZ,u,level(7.4)); float v=lum(c.rgb/max(c.a,.01)),m=.6*lum(b1.rgb/max(b1.a,.02))+.4*lum(b2.rgb/max(b2.a,.02)); return .50+(v-m)*2.3+(m-.28)*w; }
// the champion: t0 brushed, t1 lines; b[1] 1 = the one who goes next (warm, with a white edge), 0 = the last one (cold); b[2] the set of inks
kernel void poster(ARGS){
  uint2 g=g0+off; float2 sz=float2(o.get_width(),o.get_height()),u=(float2(g)+.5)/sz,p=float2(g)*b[0]; float n=spat(p); float4 s=t[0].sample(SZ,u,level(.4)); float a=smoothstep(.35,.65,s.a); float hal=0;
  if(b[1]>.5){ for(int j=0;j<20;j++){ float q=j*.31416; hal=max(hal,t[0].sample(SZ,u+4.4/b[0]*float2(cos(q),sin(q))/sz,level(1)).a);} hal=smoothstep(.35,.65,hal); } if(max(a,hal)<=0){ o.write(float4(0),g); return; }
  float3 c=CRE; if(a>0){ float3 kk=s.rgb/max(s.a,.01); float3 k; 
    if(b[1]>.5){ float z=tone(t[0],u,1.0)+(n-.5)*.17; k=z<.24?INK:z<.42?PET:z<.60?ORA:z<.80?GOL:CRE; float red=step(max(kk.g,kk.b)/max(kk.r,.01),.52)*step(.15,kk.r); k=mix(k,z<.42?float3(.46,.16,.11):float3(.72,.22,.13),red); }
    else { float z=tone(t[0],u,.9)+(n-.5)*.16; k=z<.40?INK:z<.66?PET:z<.86?TEA:float3(.63,.78,.70); k=mix(k,ORA,step(.42,kk.r-max(kk.g*.95,kk.b))); k=mix(k,CRE,step(.62,kk.r-max(kk.g*.6,kk.b))*step(.6,kk.g)); }
    float ln=t[1].sample(SZ,u,level(.3)).a; k=mix(k,INK,smoothstep(.45,.75,ln)*.85); c=mix(c,k,a); }
  c=dye(c,b[2]); c*=.96+.07*fbm(p*.9,3); float al=max(a,hal); o.write(float4(saturate(c)*al,al),g);
}
// the sheet: rays for the last games around the sun, the city, the hexagon of the fair in front of it, ink at the bottom.
// b: 0,1 size in points, 2,3 the sun, 4 radius of the hexagon (0 = none), 5 where the ink begins, 6 height of the city (0 = none), 7 how far it is moved, 8 set of inks,
// 9 how far the whole sheet has gone dark, 10 how many rays, then won (1) or lost (0), oldest first; t0 the city
kernel void fair(ARGS){
  uint2 g=g0+off; float2 sz=float2(b[0],b[1]); float2 p=(float2(g)+.5)*sz.x/float(o.get_width()); float n=spat(p); float3 c; const float2 sun=float2(b[2],b[3]); float2 r=p-sun; float rl=length(r); float an=atan2(-r.y,r.x); int N=int(b[10]); float sc=sz.y/900.; float dark=b[9];
  float u=(3.14159+.10-an)/(3.14159+.20)*N; int i=int(clamp(floor(u),0.,float(N-1))); float f=fract(u); float won=b[11+i]; bool sky=(u>0&&u<N); float fade=saturate(rl/(860*sc));
  if(sky){ float3 w=mix(CRE,GOL,smoothstep(.05,.70,fade+(n-.5)*.34)); w=mix(w,ORA,smoothstep(.72,1.25,fade+(n-.5)*.36)*.85); float3 l=mix(TEA,PET,smoothstep(.15,.62,fade+(n-.5)*.34)); l=mix(l,INK,smoothstep(.66,1.15,fade+(n-.5)*.34)); c=won>.5?w:l; float ed=min(f,1-f)*rl*(3.34/N); c=mix(c,CRE,smoothstep(1.7,.9,ed)); c=mix(c,c*.86,won>.5?smoothstep(.72,.98,f)*step(.35,n)*.6:0); }
  else c=mix(GOL,ORA,smoothstep(.2,.9,fade+(n-.5)*.3));
  if(b[6]>0){ float h=sz.y*b[6], w=h*2.; float ww=max(w,sz.x*1.02+abs(b[7])); h=ww*.5; float2 uv=(p-float2(-sz.x*.01+b[7],sz.y*.775-h))/float2(ww,h); float4 s=t[0].sample(SZ,uv,level(0)); float a=smoothstep(.4,.6,s.a); if(a>0){ float3 k=s.rgb/max(s.a,.01); float hz=smoothstep(sz.y*.44,sz.y*.70,p.y+(n-.5)*110); k=mix(k,CRE,.14*(1.-hz)); c=mix(c,k,a); } }
  if(b[4]>0){ float2 q=abs(r); float R=b[4]; float hx=max(q.x*.866+q.y*.5,q.y); float ring=abs(hx-R); if(hx<R) c=mix(CRE,GOL,smoothstep(.60,1.10,hx/R+(n-.5)*.35)); c=mix(c,INK,smoothstep(4.6,3.6,ring)); c=mix(c,CRE,smoothstep(2.2,1.4,abs(hx-R+11))); c=mix(c,TEA,smoothstep(1.9,1.1,abs(hx-R+22))); }
  if(dark>0){ float l=lum(c); float3 k=mix(INK*.82,PET,smoothstep(.16,.86,l+(n-.5)*.10)*.86); c=mix(c,k,dark); }
  { float gr=(p.y-b[5])/(150*sc)+(n-.5)*.60; c=mix(c,INK,smoothstep(.10,.72,gr)); }
  c=dye(c,b[8]); float wear=smoothstep(.79,.90,fbm(p*.42,4)); c=mix(c,dye(CRE,b[8]),wear*.24*(1-.7*dark)); c*=.95+.09*fbm(p*.9,3); c+=(h21(float2(g)+.37)-.5)*.012; o.write(float4(saturate(c),1),g);
}
"""#
}
