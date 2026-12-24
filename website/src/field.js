// Thirteen playing surfaces seen from straight above in low sun, drawn by one
// fragment shader. Used live at the top of the home page, and by scripts/art/ to
// make the still pictures in assets/art/. No photographs.
export const GLSL = `
precision highp float;
uniform vec2 uRes; uniform float uTime; uniform vec2 uBall; uniform float uR; uniform vec3 uRoll; uniform mat3 uRot; uniform float uZoom;
uniform sampler2D uWord; uniform float uHasWord; uniform vec2 uShift; uniform float uLines; uniform float uMode; uniform float uKerb;
#define PI 3.14159265
float h1(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
vec2 h2(vec2 p){float n=h1(p);return vec2(n,h1(p+n*17.3+3.1));}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+1.),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;for(int i=0;i<6;i++){s+=a*vn(p);p=mat2(1.6,1.2,-1.2,1.6)*p+7.7;a*=.5;}return s;}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
float line(float d,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(d));}
// blades: many short strokes; x = height, y = tint
vec2 blades(vec2 p,float dens,float lean){
  vec2 best=vec2(0.);
  for(int k=0;k<5;k++){
    float fk=float(k);vec2 q=rot(lean+(fk-2.)*.30)*p*dens*(1.+fk*.13)+fk*19.1;
    q.y*=.30;vec2 i=floor(q);
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
      vec2 g=vec2(x,y),r=h2(i+g+fk*3.7);vec2 d=q-i-g-r;d.x+=d.y*d.y*(r.x-.5)*.9;
      float w=.13*(1.-smoothstep(-.1,.75,d.y));float b=(1.-smoothstep(w*.4,w+.1,abs(d.x)))*step(-.55,d.y)*(1.-smoothstep(.55,.75,d.y));
      float hh=b*(.35+.65*r.y)*(.65+.35*smoothstep(-.6,.6,d.y));
      if(hh>best.x)best=vec2(hh,r.x);
    }}
  return best;}
float word(vec2 uv){return uHasWord>.5?texture2D(uWord,uv).a:0.;}
struct Mat{vec3 col;float h;float spec;float gloss;};
vec3 grassCol(vec2 b,vec3 dark,vec3 lit,float m){return mix(dark,lit,b.x*(.65+.5*b.y))*(.86+.28*m);}
Mat ground(vec2 p,vec2 uv){
  Mat o;o.spec=0.;o.gloss=20.;o.h=0.;vec3 c=vec3(.5);
  float W=word(uv);float big=fbm(p*1.3+3.);
#if SPORT==0 || SPORT==8 || SPORT==4 || SPORT==11 || SPORT==12
  float stripe;vec3 dk,lt;float ln=0.;vec3 paint=vec3(.96,.97,.93);
  #if SPORT==0
  stripe=smoothstep(-.06,.06,sin((p.x+p.y*.35)*2.6));dk=vec3(.010,.060,.012);lt=vec3(.13,.44,.055);
  ln=max(line(length(p-vec2(1.75,-1.35))-1.9,.045,.006),line(dot(p-vec2(1.75,-1.35),vec2(.94,.33)),.045,.006));
  #elif SPORT==8
  stripe=smoothstep(-.06,.06,sin(p.y*3.2+.8));dk=vec3(.0,.045,.06);lt=vec3(.05,.42,.40);
  ln=max(line(p.x+1.05,.05,.006),line(p.x-1.75,.05,.006)*step(.45,fract(p.y*1.15)));
  #elif SPORT==4
  stripe=.5;dk=vec3(.02,.09,.03);lt=vec3(.20,.50,.16);
  float ez=smoothstep(.008,-.008,dot(p-vec2(.75+uKerb,0.),vec2(.97,.24)));
  dk=mix(dk,vec3(.006,.022,.13),ez);lt=mix(lt,vec3(.035,.16,.80),ez);
  ln=max(line(dot(p-vec2(.83,0.),vec2(.97,.24)),.085,.006),max(line(dot(p-vec2(1.75,0.),vec2(.97,.24)),.03,.005),0.));
  float al=dot(p,vec2(-.24,.97));float ac=dot(p-vec2(1.3,0.),vec2(.97,.24));ln=max(ln,line(fract(al*2.6)-.5,.055,.01)*step(abs(ac),.10));
  #elif SPORT==11
  stripe=smoothstep(-.05,.05,sin(dot(p,vec2(.5,.86))*2.4));dk=vec3(.07,.02,.13);lt=vec3(.58,.26,.86);
  ln=max(line(dot(p-vec2(-.2,-.2),vec2(.6,.8)),.05,.006),line(dot(p-vec2(1.2,.6),vec2(-.8,.6)),.05,.006));
  #else
  stripe=smoothstep(.35,.65,fbm(p*.9));dk=vec3(.11,.055,.008);lt=vec3(.80,.50,.075);
  ln=max(line(length(p-vec2(-2.7,2.0))-3.0,.05,.006),line(length(p-vec2(-2.7,2.0))-1.5,.04,.006));
  #endif
  vec2 b=blades(p,24.,.35);
  c=grassCol(b,dk,lt,stripe);c*=.78+.5*big;c=mix(c,c*vec3(1.25,1.12,.7),smoothstep(.52,.75,fbm(p*3.1+9.))*.45);
  float wear=.62+.55*vn(p*46.)+.25*fbm(p*7.)-.25;
  ln*=uLines;float pm=max(ln*smoothstep(.22,.52,b.x+wear*.42),W*smoothstep(.10,.34,b.x+wear*.42));
  c=mix(c,paint*(.42+.72*b.x),clamp(pm,0.,1.)*.96);o.h=b.x*.022;
#elif SPORT==1
  // cricket: a dry pitch, cracking, with the crease painted on
  float edge=p.y*.98+p.x*.18+ .05*fbm(p*8.);
  float cr=1.;vec2 q=p*2.1+vec2(fbm(p*3.),fbm(p*3.+5.))*.75;vec2 i=floor(q);float d1=9.,d2=9.;
  for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 g=vec2(x,y);vec2 r=g+h2(i+g)-fract(q);float d=dot(r,r);if(d<d1){d2=d1;d1=d;}else if(d<d2)d2=d;}
  float ck=sqrt(d2)-sqrt(d1);float mask=smoothstep(.38,.66,fbm(p*1.4+2.));cr=mix(1.,smoothstep(.0,.055,ck),mask);
  c=mix(vec3(.30,.155,.055),vec3(.50,.285,.115),fbm(p*2.4));c*=.86+.24*vn(p*70.)+.06*sin(p.x*60.+fbm(p*5.)*9.);c*=mix(.30,1.,cr);
  c=mix(c,vec3(.50,.32,.17),smoothstep(.56,.8,fbm(p*vec2(1.,3.)+8.))*.5);
  float ln=max(line(p.x+1.15,.04,.008),line(p.x-.15,.04,.008));ln=max(ln,line(p.y-1.22,.035,.008)*step(p.x,.6));
  c=mix(c,vec3(.97,.95,.9)*(.72+.3*vn(p*60.)),max(ln*uLines,W)*smoothstep(.12,.5,fbm(p*22.)+cr*.25)*.95);
  o.h=cr*.03+vn(p*70.)*.004+fbm(p*9.)*.02;
#elif SPORT==2
  // tennis: clay, swept, with slide marks
  c=mix(vec3(.50,.11,.030),vec3(.70,.19,.055),fbm(p*2.));float sw=sin((p.y+.12*fbm(p*2.))*150.)*.5+.5;c*=.90+.07*sw+.14*vn(p*95.);
  float sl=0.;for(int k=0;k<4;k++){float f=float(k);vec2 q=rot(.5+f*.75)*(p-vec2(-1.2+f*.95,.65-f*.42));float s=smoothstep(.095,.03,abs(q.y+.05*sin(q.x*3.)))*smoothstep(.75,.2,abs(q.x));sl=max(sl,s*(.55+.45*vn(q*vec2(6.,90.))));}
  c=mix(c,vec3(.45,.12,.045),sl*.62);c=mix(c,vec3(.80,.30,.12),smoothstep(.62,.9,vn(p*140.))*.25);
  float ln=max(line(dot(p-vec2(.9,0.),vec2(.95,-.31)),.065,.006),line(dot(p-vec2(0.,-.55),vec2(.31,.95)),.065,.006)*step(dot(p-vec2(.9,0.),vec2(.95,-.31)),.0));
  c=mix(c,vec3(.97,.94,.90)*(.88+.14*vn(p*80.)),max(ln*uLines,W)*smoothstep(.16,.42,fbm(p*18.)+.12)*.96);
  o.h=sw*.0025+vn(p*95.)*.004-sl*.012+ln*.006;
#elif SPORT==3
  // basketball: maple boards, varnished, a painted key
  vec2 q=p*vec2(1.25,6.2);float row=floor(q.y);q.x+=h1(vec2(row,3.))*7.;float bd=floor(q.x);float r=h1(vec2(bd,row));
  float g=fbm(vec2(q.x*1.6+r*40.,fract(q.y)*5.+r*9.));float fine=vn(vec2(q.x*9.+r*30.,q.y*42.));
  c=mix(vec3(.44,.19,.055),vec3(.74,.42,.17),g*.8+r*.42-.1);c*=.90+.14*fine;
  float gap=min(min(fract(q.y),1.-fract(q.y))/6.2,min(fract(q.x),1.-fract(q.x))/1.25);c*=mix(.42,1.,smoothstep(0.,.0065,gap));
  float key=smoothstep(.006,-.006,p.y+.38+p.x*.0)*smoothstep(-.006,.006,p.x+.2);
  c=mix(c,vec3(.80,.085,.03)*(.80+.35*g+.12*fine),key*.94*uLines);
  float ln=max(line(p.y+.38,.035,.005)*step(-.235,p.x),line(p.x+.2,.035,.005)*step(p.y,-.345));ln=max(ln,line(length(p-vec2(1.05,-.38))-1.12,.035,.005)*step(-.38,p.y));
  ln=max(ln,line(length(p-vec2(-3.2,-.9))-1.9,.035,.005));
  c=mix(c,vec3(.98,.96,.92),max(ln*uLines,W)*.97);o.h=smoothstep(0.,.008,gap)*.003;o.spec=.55;o.gloss=26.;
#elif SPORT==5
  // formula 1: tarmac, rubber, kerb
  vec2 q=p*38.;vec2 i=floor(q);float dm=9.,id=0.;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 g=vec2(x,y);vec2 rr=h2(i+g);float d=length(g+rr-fract(q))/(.5+.5*rr.x);if(d<dm){dm=d;id=h1(i+g+4.);}}
  c=vec3(.085,.09,.105)*(.55+1.1*id*smoothstep(.85,.2,dm))+.018;c*=.75+.55*big;
  float ax=dot(p,rot(.0)*vec2(.94,-.34))-uKerb;float al=dot(p,vec2(.34,.94));
  float tr=max(smoothstep(.20,.12,abs(ax+.52+.10*sin(al*.9))),smoothstep(.20,.12,abs(ax-.42+.10*sin(al*.9+.2))));c=mix(c,vec3(.018,.018,.022),tr*(.55+.35*vn(vec2(ax*60.,al*2.))));
  float k=ax-1.22;float kb=smoothstep(-.006,.006,k)*smoothstep(.62,.61,k);float sg=step(.5,fract(al*1.05));vec3 kc=mix(vec3(.90,.055,.05),vec3(.93,.93,.91),sg)*(.80+.26*vn(p*60.))*(1.-.35*smoothstep(.6,.8,fbm(p*vec2(5.,2.))));
  c=mix(c,kc,kb);c=mix(c,vec3(.9)*(.7+.4*vn(p*70.)),max(line(k+.13,.05,.006),W)*smoothstep(.14,.5,fbm(p*16.)+.1));
  float gb=smoothstep(.61,.63,k);vec2 b=blades(p,24.,.3);c=mix(c,grassCol(b,vec3(.03,.09,.02),vec3(.25,.5,.12),.5),gb);
  o.h=mix(smoothstep(.9,.2,dm)*.012,kb>0.5?.0+.02*sin(k*40.)*.3:b.x*.03*gb,max(kb,gb));o.spec=.10;o.gloss=12.;
#elif SPORT==6
  // baseball: infield dirt, chalk, the edge of the grass
  c=mix(vec3(.24,.075,.03),vec3(.44,.155,.065),fbm(p*2.6));float gr=vn(p*110.)*.6+vn(p*52.)*.4;c*=.72+.5*gr;c=mix(c,vec3(.62,.30,.16),smoothstep(.80,.93,vn(p*80.+4.))*.55);
  float rk=sin((length(p-vec2(-3.,-2.4))+.03*fbm(p*3.))*62.);c*=.94+.07*rk;
  float e=length(p-vec2(-3.3,3.1))-2.55+.05*fbm(p*11.);float gm=smoothstep(.02,-.02,e);vec2 b=blades(p,24.,.5);
  c=mix(c,grassCol(b,vec3(.02,.075,.02),vec3(.20,.47,.12),.6)*(.8+.4*big),gm);
  float cl=dot(p-vec2(1.05,-.35),vec2(.71,.71));float ln=smoothstep(.075+.05*fbm(p*14.),.035,abs(cl))*(.55+.75*vn(p*75.));ln=max(ln,smoothstep(.62,.9,vn(p*60.))*smoothstep(.26,.04,abs(cl))*.75);ln*=uLines;
  c=mix(c,vec3(.98,.97,.95),clamp(max(ln,W*smoothstep(.15,.45,fbm(p*18.)+.1)),0.,1.));
  o.h=mix(gr*.012+rk*.004+ln*.008,b.x*.03,gm);
#elif SPORT==7
  // ice hockey: ice cut by skates, over painted lines
  c=mix(vec3(.42,.66,.80),vec3(.74,.88,.96),fbm(p*1.1+1.));
  float ln=line(dot(p-vec2(-.95,0.),vec2(.985,.17)),.20,.006);c=mix(c,vec3(.66,.012,.035),ln*.95*uLines);
  float cir=line(length(p-vec2(1.75,-.55))-1.55,.045,.006);c=mix(c,vec3(.012,.085,.50),cir*.85*uLines);c=mix(c,vec3(.012,.085,.50),smoothstep(.17,.16,length(p-vec2(1.75,-.55)))*.85*uLines);
  c=mix(c,vec3(.04,.16,.52),W*.92);
  float sc=0.;for(int k=0;k<16;k++){float f=float(k);vec2 o2=(h2(vec2(f,2.))-.5)*vec2(6.,4.);float rr=.8+4.5*h1(vec2(f,7.));float d=abs(length(p-o2-vec2(rr,0.)*(h1(vec2(f,9.))-.5)*2.)-rr);float a=atan(p.y-o2.y,p.x-o2.x);sc=max(sc,smoothstep(.0085,.0015,d)*smoothstep(.25,.6,vn(vec2(a*3.+f*5.,f)))*(.45+.55*h1(vec2(f,1.))));}
  float fr=smoothstep(.5,.85,fbm(p*vec2(6.,7.)))*.5+vn(p*120.)*.08;c=mix(c,vec3(.98,1.,1.),clamp(sc*.95+fr*.34,0.,1.));
  o.h=-sc*.018+fr*.004;o.spec=.8;o.gloss=60.;
#elif SPORT==9
  // golf: green, fringe, hole
  float e=length((p-vec2(.6,-.1))*vec2(.72,1.))-1.12+.16*(fbm(p*.8)-.5);float gn=smoothstep(.015,-.015,e);
  vec2 b=blades(p,24.,.4);vec2 b2=blades(p,46.,.2);float st=smoothstep(-.1,.1,sin(dot(p,vec2(.8,.6))*5.2));
  vec3 rough=grassCol(b,vec3(.015,.060,.008),vec3(.14,.36,.045),.5)*(.8+.4*big);vec3 grn=mix(vec3(.24,.47,.055),vec3(.40,.64,.10),st*.6+b2.x*.4);
  c=mix(rough,grn*(.9+.2*big),gn);c=mix(c,vec3(.97,.98,.93),W*.92);
  float hd=length(p-vec2(1.28,.28));c=mix(c,vec3(.95),smoothstep(.165,.158,hd)*smoothstep(.135,.142,hd));c=mix(c,vec3(.012,.02,.01)+.10*smoothstep(-.12,.14,-(p.x-1.28)*.7+(p.y-.28)*.7),smoothstep(.142,.136,hd));
  o.h=mix(b.x*.032,b2.x*.005,gn);
#elif SPORT==13
  c=mix(vec3(uShift.x),vec3(uShift.x),1.);c=uShift.y<.5?vec3(.80,.79,.77)*(.96+.05*vn(p*60.)):uShift.y<1.5?vec3(.012,.013,.017)*(.9+.3*vn(p*60.)):vec3(.0);
  if(uShift.y>1.5){float wear13=fbm(p*3.);vec2 b=blades(p,24.,.35);c=grassCol(b,vec3(.010,.060,.012),vec3(.13,.44,.055),.5);float pm=W*smoothstep(.10,.34,b.x+wear13*.42+.10);c=mix(c,vec3(.80,.80,.78)*(.55+.55*b.x),pm);o.h=b.x*.022;}
#elif SPORT==10
  // mma: canvas under the shadow of the fence
  float wv=sin(p.x*330.)*sin(p.y*330.);c=vec3(.60,.585,.56)*(.93+.05*wv)*(.84+.26*fbm(p*1.7));
  c=mix(c,vec3(.42,.36,.33),smoothstep(.52,.78,fbm(p*vec2(2.4,3.4)+4.))*.22);
  float a=dot(p-vec2(-.35,.1),vec2(.924,-.383));c=mix(c,vec3(.56,.012,.045)*(.85+.2*fbm(p*8.)),smoothstep(-.008,.008,a-.95));c=mix(c,vec3(.07,.07,.08),line(a-.95,.05,.006));
  c=mix(c,vec3(.035,.035,.045),W*(.86+.14*vn(p*70.)));o.h=wv*.0014+fbm(p*2.2)*.05;o.spec=.05;
#endif
  o.col=c;return o;}
// what lies on the surface: normal and color at a unit-sphere point
float seam(float d,float w){return smoothstep(w,w*.35,abs(d));}
#if SPORT==0
vec4 thing(vec3 n,out float bump){ // classic panels
  float g=1.618034,gi=.618034;float a=-1.,b=-1.,id=0.;
  for(int i=0;i<32;i++){float f=float(i);float s1=mod(f,2.)<1.?1.:-1.,s2=mod(floor(f/2.),2.)<1.?1.:-1.,s3=mod(floor(f/4.),2.)<1.?1.:-1.;vec3 v;float w=1.;
    if(f<4.)v=vec3(0,s1,s2*g);else if(f<8.)v=vec3(s1,s2*g,0);else if(f<12.)v=vec3(s2*g,0,s1);
    else{w=1.0265;if(f<20.)v=vec3(s1,s2,s3);else if(f<24.)v=vec3(s1*gi,0,s2*g);else if(f<28.)v=vec3(0,s2*g,s1*gi);else v=vec3(s2*g,s1*gi,0);}
    float d=dot(n,normalize(v))*w;if(d>a){b=a;a=d;id=f;}else if(d>b)b=d;}
  float e=seam(a-b,.016);float pent=id<12.?1.:0.;bump=-e+.35*smoothstep(0.,.10,a-b);vec3 c=mix(vec3(.93,.93,.90),vec3(.018,.018,.026),pent);return vec4(c*(1.-.6*e),.45);}
#elif SPORT==1
vec4 thing(vec3 n,out float bump){float s=n.y;float st=0.;float an=atan(n.z,n.x);for(int k=1;k<=3;k++){float yy=float(k)*.055-.015;st=max(st,smoothstep(.013,.006,abs(abs(s)-yy))*step(.35,fract(an*22.)));}
  bump=smoothstep(.16,.12,abs(s))*.5+st*.6;vec3 c=mix(vec3(.38,.006,.012),vec3(.56,.018,.022),fbm(n.xy*6.+n.z*3.));c*=.85+.25*vn(n.xz*30.);c=mix(c,vec3(.93,.86,.74),st);c*=1.-.45*seam(s,.012);return vec4(c,.75);}
#elif SPORT==2 || SPORT==6
vec4 thing(vec3 n,out float bump){ // one curved seam
  float b=.44;float c2=2.*sqrt(b*(1.-b));float best=9.;float at=0.;vec3 pv=normalize(vec3(1.,0.,0.));for(int i=1;i<=56;i++){float t=float(i)/56.*2.*PI;vec3 q=normalize(vec3((1.-b)*cos(t)+b*cos(3.*t),(1.-b)*sin(t)-b*sin(3.*t),c2*sin(2.*t)));vec3 ab=q-pv;float k=clamp(dot(n-pv,ab)/dot(ab,ab),0.,1.);float d=distance(n,pv+ab*k);if(d<best){best=d;at=(float(i)-1.+k)/56.;}pv=q;}
  #if SPORT==2
  float fz=vn(n.xy*70.+n.z*50.)*.6+vn(n.yz*130.)*.4;bump=fz*.42-smoothstep(.06,.02,best)*.5;vec3 c=mix(vec3(.48,.66,.012),vec3(.76,.90,.06),fz);c=mix(c,vec3(.93,.95,.86),smoothstep(.048,.036,best));return vec4(c,.0);
  #else
  float s=smoothstep(.105,.092,best)*smoothstep(.020,.028,best)*smoothstep(.10,.17,abs(fract(at*92.-best*7.)-.5));s*=1.;bump=s*.7-smoothstep(.022,.01,best)*.8;vec3 c=vec3(.95,.93,.89)*(.94+.08*vn(n.xy*14.));c=mix(c,vec3(.78,.05,.07),s);c*=1.-.35*smoothstep(.02,.008,best);return vec4(c,.25);
  #endif
}
#elif SPORT==3
vec4 thing(vec3 n,out float bump){float s=min(abs(n.x),abs(n.y));float r=abs(length(n.xz-vec2(0.,0.))-0.);float cv=min(abs(abs(n.x)-.62-.28*n.y*n.y*0.),9.);s=min(s,abs(abs(n.x)-(.50+.38*n.y*n.y)));float g=smoothstep(.026,.016,s);
  vec2 q=vec2(atan(n.z,n.x)*14.,n.y*46.);q.x*=2.6;vec2 f=fract(q+vec2(mod(floor(q.y),2.)*.5,0.))-.5;float pb=smoothstep(.42,.12,length(f));bump=mix(pb*.30,-1.,g);vec3 c=mix(vec3(.55,.115,.018),vec3(.80,.215,.035),pb*.55+.3*vn(n.xy*5.));return vec4(mix(c,vec3(.03,.022,.02),g),.35);}
#elif SPORT==4
vec4 thing(vec3 n,out float bump){float sm=smoothstep(.02,.01,abs(n.y))*.0+smoothstep(.018,.008,abs(abs(atan(n.y,n.z))-1.05));float pb=smoothstep(.45,.1,length(fract(vec2(n.x*34.,atan(n.y,n.z)*20.))-.5));
  float lc=0.;float a=atan(n.y,n.z);lc=smoothstep(.028,.018,abs(a))*step(abs(n.x),.40);float x=n.x*13.;lc=max(lc,smoothstep(.20,.13,abs(fract(x)-.5))*step(abs(a),.17)*step(abs(n.x),.385));
  float bn=smoothstep(.022,.016,abs(abs(n.x)-.70))*0.+smoothstep(.055,.050,abs(abs(n.x)-.70))*step(-.2,n.z);bump=pb*.28+lc*.9-sm;vec3 c=mix(vec3(.17,.048,.016),vec3(.30,.09,.03),pb*.4+.6*fbm(n.xy*4.));c=mix(c,vec3(.95,.94,.9),max(lc,bn));c*=1.-.6*sm;return vec4(c,.42);}
#elif SPORT==8 || SPORT==11
vec4 thing(vec3 n,out float bump){float a=atan(n.y,n.z);float sm=smoothstep(.024,.010,abs(abs(fract(a/(PI*.5)+.5)-.5)-.0)*1.57);float pb=smoothstep(.42,.1,length(fract(vec2(n.x*26.,a*14.))-.5));bump=pb*.35-sm;
  #if SPORT==8
  vec3 c=vec3(.95,.95,.92);float bd=smoothstep(.0,.02,abs(n.x)-.60);c=mix(c,vec3(.98,.42,.08),bd);c=mix(c,vec3(.02,.10,.14),smoothstep(.03,.02,abs(abs(n.x)-.55)));
  #else
  vec3 c=vec3(.97,.95,.92);float w=n.x+.22*sin(a*1.);c=mix(c,vec3(.98,.80,.10),smoothstep(.01,-.01,abs(abs(w)-.48)-.13));
  #endif
  return vec4(c*(1.-.5*sm),.35);}
#elif SPORT==12
vec4 thing(vec3 n,out float bump){float a=atan(n.y,n.z);float sm=smoothstep(.022,.010,abs(fract(a/(PI*.5)+.5)-.5)*1.57);float lc=smoothstep(.20,.13,abs(fract(n.x*15.)-.5))*step(abs(a),.13)*step(abs(n.x),.27);float gr=vn(n.xy*60.);bump=gr*.25-sm+lc*.8;vec3 c=mix(vec3(.50,.012,.012),vec3(.70,.035,.022),fbm(n.xy*5.));c=mix(c,vec3(.97,.93,.85),lc);return vec4(c*(1.-.5*sm),.55);}
#elif SPORT==9
vec4 thing(vec3 n,out float bump){ // dimples on a spiral lattice
  float N=330.;float d0=9.;float y=n.y;float k=(1.-y)*.5*N;for(int i=-24;i<=24;i++){float j=floor(k)+float(i);if(j<0.||j>N)continue;float yy=1.-2.*(j+.5)/N;float r=sqrt(max(0.,1.-yy*yy));float t=2.399963*j;d0=min(d0,distance(n,vec3(cos(t)*r,yy,sin(t)*r)));}
  bump=smoothstep(.0,.092,d0)*1.15;return vec4(vec3(.97,.97,.95),.55);}
#elif SPORT==13
vec4 thing(vec3 n,out float bump){
  float b1=n.x+.34*(n.y*n.y)-.06,b2=n.y-.34*(n.x*n.x)+.08;float e=max(seam(b1,.030),seam(b2,.030));bump=0.;vec3 c;float sp=.4;
  if(b1<0.&&b2>=0.){ // tennis
    float fz=vn(n.xy*70.+n.z*50.)*.6+vn(n.yz*130.)*.4;bump=fz*.42;c=mix(vec3(.50,.68,.012),vec3(.78,.92,.06),fz);float s=smoothstep(.040,.028,abs(length(n.xy-vec2(-1.08,.98))-.80));c=mix(c,vec3(.95),s);bump-=s*.4;sp=0.;}
  else if(b1>=0.&&b2>=0.){ // basketball
    vec2 q=vec2(n.x*40.,n.y*46.);vec2 f=fract(q+vec2(mod(floor(q.y),2.)*.5,0.))-.5;float pb=smoothstep(.45,.1,length(f));bump=pb*.3;c=mix(vec3(.62,.13,.018),vec3(.88,.24,.035),pb*.6+.2);float s=smoothstep(.030,.020,abs(length(n.xy-vec2(1.10,1.02))-.78));c=mix(c,vec3(.02,.016,.016),s);bump-=s*.9;}
  else if(b1<0.){ // cricket
    c=mix(vec3(.40,.006,.012),vec3(.60,.018,.022),fbm(n.xy*6.));float d=length(n.xy-vec2(-1.12,-1.02))-.80;float a=atan(n.y+1.02,n.x+1.12);float s=0.;for(int k=0;k<3;k++)s=max(s,smoothstep(.016,.008,abs(d+float(k)*.060-.06))*step(.35,fract(a*20.)));c=mix(c,vec3(.95,.88,.76),s);bump=s*.6;sp=.75;}
  else{ // football
    c=vec3(1.05,1.05,1.02);vec2 q=n.xy-vec2(.46,-.50);float a=atan(q.y,q.x)+.3;float k=PI*2./5.;float d=cos(floor(.5+a/k)*k-a)*length(q);c=mix(c,vec3(.018,.018,.026),smoothstep(.172,.164,d));float f=abs(fract((a+k*.5)/k)-.5)*k*length(q);float s=step(.17,d)*smoothstep(.016,.008,f);c=mix(c,vec3(.25),s);bump=-s-.6*smoothstep(.02,.0,abs(d-.168));}
  c*=1.-.85*e;bump-=e*1.2;return vec4(c,sp);}
#else
vec4 thing(vec3 n,out float bump){bump=0.;return vec4(.05,.05,.055,.5);}
#endif
vec3 roll(vec3 v){return uRot*v;}
vec3 radii(){
#if SPORT==4
  return vec3(1.42,.80,.80);
#elif SPORT==8 || SPORT==11
  return vec3(1.34,.86,.86);
#elif SPORT==12
  return vec3(1.30,.84,.84);
#else
  return vec3(1.);
#endif
}
#ifdef LIVE
uniform sampler2D uCol;uniform sampler2D uNrm;
#endif
void surface(vec2 p,vec2 uv,out Mat m,out vec3 n){
#ifdef LIVE
  vec4 a=texture2D(uCol,uv),b=texture2D(uNrm,uv);m.col=a.rgb*a.rgb;m.spec=b.b;m.gloss=26.;m.h=0.;n=vec3(b.rg*2.-1.,0.);n.z=sqrt(max(.05,1.-dot(n.xy,n.xy)));
#else
  float e=.0028*uZoom*.5;m=ground(p,uv);float hx=ground(p+vec2(e,0.),uv+vec2(e,0.)/uZoom*vec2(uRes.y/uRes.x,1.)).h,hy=ground(p+vec2(0.,e),uv+vec2(0.,e)/uZoom).h;
  n=normalize(vec3((m.h-hx)/e*.55,(m.h-hy)/e*.55,1.));
#endif
}
vec3 shade(vec2 fc){
  vec2 uv=fc/uRes;vec2 p=(fc-.5*uRes)/uRes.y*uZoom+uShift*float(SPORT!=13);
  vec3 L=normalize(vec3(-.74,.42,.40));vec3 sun=vec3(1.38,1.20,.98)*1.55;vec3 sky=vec3(.30,.38,.52)*.95;
#if SPORT==8 || SPORT==11
  sun=vec3(1.12,1.18,1.28)*1.55;sky=vec3(.24,.32,.55)*.8;
#elif SPORT==7
  sun=vec3(1.1,1.12,1.15)*1.12;sky=vec3(.42,.52,.66)*.8;
#elif SPORT==10
  sun=vec3(1.3,1.22,1.1)*1.45;
#endif
  Mat m;vec3 n;surface(p,uv,m,n);
  vec3 rd=radii()*uR;float yaw=uRoll.z;vec2 q=rot(yaw)*(p-uBall);vec3 Lq=vec3(rot(yaw)*L.xy,L.z);
  float sh=1.,occ=1.;vec3 col;
#if SPORT==10
  // fence: a diamond mesh between the sun and the canvas
  vec2 f=rot(.785)*(p*vec2(1.,.72))*3.1;f+=.05*vec2(fbm(p*2.),fbm(p*2.+4.))+uBall*.35;vec2 a=abs(fract(f)-.5);float ms=min(a.x,a.y);float fall=.5+.5*smoothstep(-2.2,1.6,dot(p,vec2(-.6,.8)));
  sh=mix(1.,smoothstep(.018,.075,ms),.93);float post=smoothstep(.16,.24,abs(dot(p-vec2(-1.55,.2),vec2(.80,.60))));sh*=mix(.06,1.,post);
#elif SPORT==5
  // a slick tyre standing on its side wall
  float R=uR*1.25;float H=uR*.95;vec2 d=p-uBall;float md=9.;for(int i=0;i<=14;i++){float t=float(i)/14.;vec2 s=d+L.xy/L.z*H*t;float dd=abs(length(s)-R*.76)-R*.24;md=min(md,dd-0.);}
  sh=smoothstep(-.03,.05,md);occ=.45+.55*smoothstep(0.,.55,length(d)-R);
#elif SPORT==7
  float H=uR*.52;vec2 d=p-uBall;float md=9.;for(int i=0;i<=8;i++){vec2 s=d+L.xy/L.z*H*float(i)/8.;md=min(md,length(s)-uR);}sh=smoothstep(-.02,.05,md);occ=.6+.4*smoothstep(0.,.35,length(d)-uR);
#else
  {vec3 ro=vec3(q,-rd.z)/rd,dl=Lq/rd;float b=dot(ro,dl),a=dot(dl,dl),c=dot(ro,ro);float dc=sqrt(max(0.,c-b*b/a));float t=-b/a;float pen=.035+.10*clamp(t*-1.,0.,1.);sh=t<0.&&false?1.:smoothstep(1.-.05,1.+.09,dc);if(b>0.)sh=1.;sh=min(1.,sh);float dd=length(q/rd.xy);occ=.35+.65*smoothstep(.55,1.75,dd);}
#endif
  float df=max(0.,dot(n,L));vec3 hv=normalize(L+vec3(0,0,1));
  col=m.col*(sun*df*sh*1.55+sky*occ*(.72+.28*n.z));col+=m.spec*sun*pow(max(0.,dot(n,hv)),m.gloss)*sh*.35;
#if SPORT==3
  col+=vec3(1.,.93,.8)*.20*smoothstep(1.5,0.,length((p-vec2(-1.7,1.05))*vec2(.6,1.1)))*sh;
#endif
  // the thing itself
#if SPORT==5
  {vec2 d=p-uBall;float r=length(d);float w=R*.24;float k=(r-R*.76)/w;if(abs(k)<1.){vec2 dir=d/r;vec3 nn=normalize(vec3(dir*k*abs(k)*1.25,sqrt(max(.0,1.-pow(abs(k),4.)))+.12));float a=atan(d.y,d.x)+uRoll.x;vec3 c=vec3(.028,.028,.032);
     float band=smoothstep(.055,.04,abs(k-.16));band*=step(.5,abs(fract(a/(2.*PI)*2.)-.5)*2.+.18);c=mix(c,vec3(.97,.78,.04),band);c*=1.+.35*sin(k*34.)*.4;
     float dfb=max(0.,dot(nn,L));vec3 tc=c*(sun*dfb*1.7+sky*1.2)+vec3(.34)*pow(max(0.,dot(nn,hv)),18.)*1.1;col=mix(col,tc,smoothstep(1.,.965,abs(k)));}
   float ri=R*.52;if(r<ri){float a=atan(d.y,d.x)+uRoll.x;float sp=smoothstep(.13,.09,abs(fract(a/(2.*PI)*10.)-.5)*r/ri*1.6+.02);float hub=smoothstep(.24,.22,r/ri);float rim=smoothstep(.86,.90,r/ri);float me=max(max(sp*step(r/ri,.9),hub),rim);vec3 c=mix(vec3(.012),vec3(.30,.31,.33)*(.7+.9*max(0.,dot(normalize(vec3(d/ri*.8,1.)),L))),me);c=mix(c,vec3(.85,.06,.06),smoothstep(.12,.10,r/ri));float sd=smoothstep(-.05,.02,length(d+L.xy/L.z*uR*.30)-ri*.98);c*=mix(1.,.35,sd*0.+smoothstep(ri*.35,ri*1.1,length(d-L.xy*ri*1.25)-ri*.2)*0.);col=mix(col,c*1.25,smoothstep(ri,ri*.985,r));}}
#elif SPORT==7
  {vec2 d=p-uBall;float r=length(d)/uR;if(r<1.){float k=smoothstep(.90,1.,r);vec3 nn=normalize(vec3(d/uR*k*1.7,1.));nn=normalize(nn+vec3(vn(d*90.)-.5,vn(d*90.+7.)-.5,0.)*.10);vec3 c=vec3(.030,.032,.040)*(.8+.5*fbm(d*8.));float dfb=max(0.,dot(nn,L));vec3 pc=c*(sun*dfb*2.2+sky*1.8)+vec3(.55,.62,.72)*pow(max(0.,dot(nn,hv)),22.)*.55*k+vec3(.10)*smoothstep(.012,.004,abs(r-.86));col=mix(col,pc,smoothstep(1.,.985,r));}}
#elif SPORT!=10
  {vec2 s=q/rd.xy;float r2=dot(s,s);if(r2<1.02){float z=sqrt(max(0.,1.-r2));vec3 u=vec3(s,z);vec3 bn=normalize(u/rd);float bp,b1,b2;vec3 ru=roll(u);vec4 c=thing(ru,bp);float ee=.010;vec3 tx=normalize(cross(vec3(0,1,0),u)+1e-4),ty=cross(u,tx);thing(roll(normalize(u+tx*ee)),b1);thing(roll(normalize(u+ty*ee)),b2);
     bn=normalize(bn-(tx*(b1-bp)+ty*(b2-bp))/ee*.020);float dfb=max(0.,dot(bn,Lq));float wrap=max(0.,(dot(bn,Lq)+.25)/1.25);float fres=pow(1.-max(0.,bn.z),3.);
     vec3 bounce=mix(m.col,vec3(.12),.7)*.8*max(0.,1.-bn.z)*sun*.30;vec3 lit=c.rgb*(sun*(dfb*.85+wrap*.15)*1.55+sky*(.50+.5*bn.z)+bounce);lit+=c.a*sun*(pow(max(0.,dot(bn,normalize(Lq+vec3(0,0,1)))),46.)*.50+pow(max(0.,dot(bn,normalize(Lq+vec3(0,0,1)))),9.)*.09);lit+=sky*fres*.16*c.a;
     float aa=2.2/uRes.y*uZoom/uR;col=mix(col,lit,smoothstep(1.,1.-aa*2.,sqrt(r2)));}}
#endif
  return col;}
vec3 tone(vec3 c){c*=.66;c=(c*(2.51*c+.03))/(c*(2.43*c+.59)+.14);return pow(clamp(c,0.,1.),vec3(1./2.2));}
float cut(vec2 fc){vec2 p=(fc-.5*uRes)/uRes.y*uZoom+uShift*float(SPORT!=13);vec2 q=rot(uRoll.z)*(p-uBall);float d=length(q/(radii().xy*uR));
#if SPORT==5
 d=length(p-uBall)/(uR*1.25);
#elif SPORT==10
 d=2.;
#endif
 return 1.-smoothstep(.985,1.,d);}
#ifdef BAKE
void main(){vec4 c=vec4(0.);for(int y=0;y<2;y++)for(int x=0;x<2;x++){vec2 fc=gl_FragCoord.xy+(vec2(x,y)+.5)*.5-.5;vec2 uv=fc/uRes;vec2 p=(fc-.5*uRes)/uRes.y*uZoom;Mat m;vec3 n;surface(p,uv,m,n);c+=uMode<2.5?vec4(sqrt(clamp(m.col,0.,1.)),1.):vec4(n.xy*.5+.5,m.spec,1.);}gl_FragColor=c/4.;}
#else
void main(){vec3 c=vec3(0.);
  for(int y=0;y<AA;y++)for(int x=0;x<AA;x++)c+=tone(shade(gl_FragCoord.xy+(vec2(x,y)+.5)/float(AA)-.5));
  c/=float(AA*AA);vec2 u=gl_FragCoord.xy/uRes-.5;c*=1.-.42*dot(u,u);c+=(h1(gl_FragCoord.xy+uTime)-.5)*.022;float al=uMode>.5?cut(gl_FragCoord.xy):1.;gl_FragColor=vec4(c*al,al);}
#endif
`;
export const ORDER=["football","cricket","tennis","basketball","american-football","racing","baseball","hockey","rugby-union","golf","mma","rugby-league","australian-football","mark"];
export function program(gl,sport,aa,flag=""){
  const mk=(t,s)=>{const o=gl.createShader(t);gl.shaderSource(o,s);gl.compileShader(o);if(!gl.getShaderParameter(o,gl.COMPILE_STATUS))throw new Error(ORDER[sport]+": "+gl.getShaderInfoLog(o));return o};
  const p=gl.createProgram();gl.attachShader(p,mk(gl.VERTEX_SHADER,"attribute vec2 a;void main(){gl_Position=vec4(a,0.,1.);}"));gl.attachShader(p,mk(gl.FRAGMENT_SHADER,(flag&&`#define ${flag}\n`)+`#define SPORT ${sport}\n#define AA ${aa}\n`+GLSL));gl.linkProgram(p);if(!gl.getProgramParameter(p,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(p));return p}

/** The turn that `v` (a vector: direction is the axis, length the angle) stands for. */
export function turn([x,y,z]){const a=Math.hypot(x,y,z);if(a<1e-6)return [1,0,0,0,1,0,0,0,1];const c=Math.cos(a),s=Math.sin(a),t=1-c;x/=a;y/=a;z/=a;return [t*x*x+c,t*x*y+s*z,t*x*z-s*y,t*x*y-s*z,t*y*y+c,t*y*z+s*x,t*x*z+s*y,t*y*z-s*x,t*z*z+c]}
export const times=(a,b)=>{const o=[];for(let c=0;c<3;c++)for(let r=0;r<3;r++)o.push(a[r]*b[c*3]+a[r+3]*b[c*3+1]+a[r+6]*b[c*3+2]);return o};
