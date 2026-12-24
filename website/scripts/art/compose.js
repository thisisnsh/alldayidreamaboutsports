// How each picture is put together: the words, where the ball lies, how it is turned.
import {program,ORDER,turn} from "/src/field.js";
export const WORDS={football:["GOAL"],cricket:["WICKET"],tennis:["SET","WON"],basketball:["OVER","TIME"],"american-football":["TOUCH","DOWN"],racing:["NEW","LEADER"],baseball:["HOME","RUN"],hockey:["SHOOT","OUT"],"rugby-union":["TRY"],golf:["WINNER"],mma:["RESULT"],"rugby-league":["RED","CARD"],"australian-football":["FIRST","BOUNCE"]};
const ST=["ultra-condensed","extra-condensed","condensed","semi-condensed","normal","semi-expanded","expanded","extra-expanded"];
export const fonts=()=>Promise.all(ST.map(s=>document.fonts.load(`900 ${s} 100px Any`,"GOAL")));
export function paint(lines,W,H,box=[.05,.16,.9,.68]){const c=document.createElement("canvas");c.width=W;c.height=H;const x=c.getContext("2d");if(!lines)return c;
 x.fillStyle="#fff";const [bx,by,bw,bh]=box.map((v,i)=>v*(i%2?H:W));const gap=H*.035;const lh=(bh-gap*(lines.length-1))/lines.length;
 lines.forEach((word,n)=>{let best;for(const st of ST){x.font=`900 ${st} 400px Any`;x.letterSpacing=word.length>5?"26px":"14px";const m=x.measureText(word);const w=m.actualBoundingBoxRight+m.actualBoundingBoxLeft-(word.length>5?26:14)*0,h=x.measureText("H").actualBoundingBoxAscent;const e=Math.abs(Math.log((bw/w)/(lh/h)));if(!best||e<best.e)best={e,st,m,w,h}}
  x.font=`900 ${best.st} 400px Any`;const sx=bw/best.w,sy=Math.min(lh/best.h,sx*1.9);x.setTransform(sx,0,0,sy,bx+best.m.actualBoundingBoxLeft*sx,by+n*(lh+gap)+lh/2+best.h*sy/2);x.fillText(word,0,0)});return c}
// [x,y,radius, roll x,roll y,yaw]
export const WIDE={football:[1.18,-.30,.36,1.1,.5,.4],cricket:[-.62,.38,.30,.35,.9,.35],tennis:[1.32,.36,.30,.5,.7,.6],basketball:[1.36,.02,.42,.35,.35,.5],"american-football":[1.36,.40,.32,.1,.25,.55],racing:[1.40,.42,.32,.4,0,0],baseball:[1.42,-.30,.30,.7,.3,.5],hockey:[1.44,-.34,.30,0,0,0],"rugby-union":[-.78,-.42,.34,.15,.4,-.5],golf:[.98,-.66,.20,.4,.2,.1],mma:[0,0,.3,0,0,0],"rugby-league":[1.38,.42,.32,.2,.5,.65],"australian-football":[1.38,.42,.32,.1,.2,-.45]};
export const SQ={football:[.50,-.30,.30],cricket:[-.50,.32,.28],tennis:[.62,.42,.26],basketball:[.58,.02,.32],"american-football":[.56,.46,.24],racing:[.60,.46,.25],baseball:[.62,-.42,.26],hockey:[.62,-.42,.26],"rugby-union":[-.40,-.42,.28],golf:[.46,-.66,.18],mma:[0,0,.2],"rugby-league":[.58,.46,.25],"australian-football":[.58,.46,.25]};
export function draw(sport,W,H,o={}){const s=ORDER.indexOf(sport);const g=document.createElement("canvas");g.width=W;g.height=H;const gl=g.getContext("webgl",{preserveDrawingBuffer:true,antialias:false,premultipliedAlpha:true,alpha:true});
 const p=program(gl,s,o.aa||2);gl.useProgram(p);const b=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,b);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),gl.STATIC_DRAW);const a=gl.getAttribLocation(p,"a");gl.enableVertexAttribArray(a);gl.vertexAttribPointer(a,2,gl.FLOAT,false,0,0);
 const u=n=>gl.getUniformLocation(p,n);const B=o.ball||WIDE[sport];const R=o.roll||(WIDE[sport]||[0,0,0,0,0,.18]).slice(3);
 gl.viewport(0,0,W,H);gl.uniform2f(u("uRes"),W,H);gl.uniform2f(u("uBall"),B[0],B[1]);gl.uniform1f(u("uR"),B[2]);gl.uniform3f(u("uRoll"),...R);gl.uniformMatrix3fv(u("uRot"),false,turn([-R[1],R[0],0]));gl.uniform1f(u("uZoom"),o.zoom||2);gl.uniform2f(u("uShift"),...(o.shift||[0,0]));gl.uniform1f(u("uTime"),1);gl.uniform1f(u("uKerb"),o.kerb||0);
 const t=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,t);gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,paint(o.words,W,H,o.box));for(const [k,v] of [[gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE],[gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE],[gl.TEXTURE_MIN_FILTER,gl.LINEAR],[gl.TEXTURE_MAG_FILTER,gl.LINEAR]])gl.texParameteri(gl.TEXTURE_2D,k,v);
 gl.uniform1i(u("uWord"),0);gl.uniform1f(u("uHasWord"),o.words?1:0);gl.uniform1f(u("uLines"),o.words?0:1);gl.uniform1f(u("uMode"),o.cut?1:0);
 // in strips, so a big picture doesn't stall the graphics card
 gl.enable(gl.SCISSOR_TEST);for(let y=0;y<H;y+=200){gl.scissor(0,y,W,200);gl.drawArrays(gl.TRIANGLES,0,3);gl.finish()}
 return g}
