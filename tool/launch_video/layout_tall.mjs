// The tall layout (1080x1920), made from scene.html. Text stays between y 250 and 1536.
// Run by build.mjs. If scene.html changed, a replacement that no longer
// matches stops with the text it was looking for: update it here.
export function tall(s){
const r=(a,b)=>{if(!s.includes(a))throw new Error('missing in scene.html: '+a);s=s.replaceAll(a,()=>b)};
r('body{width:1920px;height:1080px','body{width:1080px;height:1920px');r('1200px 900px at var(--lx,72%) 45%','1000px 1300px at 50% 58%');r('(1-inn)*1920-ou*1920','(1-inn)*1080-ou*1080');
// Opening and library
r('id="t1" style="left:142px;top:290px;font-size:164px"','id="t1" style="left:80px;top:262px;font-size:146px"');
r('id="t1b" style="left:142px;top:454px;font-size:164px"','id="t1b" style="display:none"');
r('id="t2" style="left:142px;top:618px;font-size:164px','id="t2" style="left:80px;top:410px;font-size:146px');
r("words('t1','Leave the')","words('t1','Leave the binders')");
r('width="190" height="176" style="position:absolute;left:142px;top:250px;','width="142" height="132" style="position:absolute;left:82px;top:252px;');
r('left:134px;top:478px;font-size:158px','left:74px;top:396px;font-size:158px');r('left:142px;top:672px;font-size:48px','left:82px;top:574px;font-size:45px');
r('S=.84,TX=1150,TY=38','S=1,TX=123,TY=692');r("place('tabA',TX,mix(TY,58,z)+(1-up)*1150,mix(S,1.16,z)+d)","place('tabA',mix(TX,64,z),TY+(1-up)*1300,mix(S,1.34,z)+d)");
r(s.match(/const PILE=.*;/)[0],'const PILE=[[250,1180,-19,1,-20],[830,1080,14,3,-20],[300,1560,9,4,-20],[760,1620,-8,2,-20],[960,1480,22,1,-20],[420,1050,6,3,-20],[620,1300,-4,4,-20],[930,1180,-12,2,-20],[330,1400,-28,4,2],[760,1380,11,1,8],[480,1560,18,3,14],[800,1150,-20,4,19],[420,1260,-10,1,24],[590,1330,5,2,30]];');
r('x+(1-l)*260','x+(1-l)*1100');r('y-(1-l)*1250','y+(1-l)*500');r('mix(1.02,.7,l)','mix(1,.78,l)');
// Markup
r('left:130px;top:350px;font-size:136px','left:78px;top:250px;font-size:146px');r('left:136px;top:664px">Pens, highlighters,<br>stamps and text','left:84px;top:562px">Pens, highlighters, stamps and text');
r("y=mix(70,-275,io(k(f,223,251)))-k(f,175,275)*18;","y=692;");r("place('tabB',790,y,1.3)","place('tabB',56-k(f,175,275)*8,y,1.16+k(f,175,275)*.02)");
// Setlist, in the editor's upright layout
r('id="tabC" style="width:1194px;height:834px"','id="tabC" style="width:834px;height:1194px"');
r('left:1384px;top:352px;font-size:100px">A whole<br>concert<br>','left:78px;top:250px;font-size:146px">A whole concert<br>');
r('left:1388px;top:690px;font-size:36px">Tap the pieces in.<br>Play','left:84px;top:562px;font-size:40px">Tap the pieces in. Play');
r("s=1.06+.012*k(f,275,375);place('tabC',46-k(f,275,375)*6,98-k(f,275,375)*5,s)","s=1.16+.012*k(f,275,375);place('tabC',56-k(f,275,375)*5,692,s)");
r('frames/setlist/','frames/tall_setlist/');r('T=TAPS.wide','T=TAPS.tall');
// Page turns
r('left:138px;top:215px;font-size:136px','left:78px;top:250px;font-size:146px');
r('id="w0" style="top:566px"','id="w0" style="left:82px;top:590px"');r('id="w1" style="top:662px"','id="w1" style="left:330px;top:590px"');r('id="w2" style="top:758px"','id="w2" style="left:622px;top:590px"');
r('Tap the screen','Tap');r('Press a pedal','Pedal');r('Turn your head','Turn your head');
r('gap:30px;font:500 46px W','gap:16px;font:500 40px W');r('.way svg{width:62px;height:62px}','.way svg{width:52px;height:52px}');r('translateX(${on*14}px)','translateY(${-on*5}px)');
r("place('tabT',1150-k(f,375,475)*10,38,.84+.006*k(f,375,475))","place('tabT',123-k(f,375,475)*4,692,1+.01*k(f,375,475))");
// Ensemble
r('left:0;right:0;top:52px;text-align:center;font-size:112px">Everyone <em>','left:78px;top:250px;font-size:138px">Everyone<br><em>');
r('left:0;right:0;top:184px;text-align:center;font-size:38px','left:84px;top:562px;font-size:40px');
r("place('d2',960-417*.62,296+u(0),.62);place('d1',330,494+u(5),.62);place('d3',1330,392+u(8),.507);","place('d2',60,700+u(0),.76);place('d3',738,700+u(5),.36);place('d1',744,1216+u(8),.69);");
r("style.left='894px';$('lead').style.top=(270+u(0))","style.left='310px';$('lead').style.top=(664+u(0))");
// Ending
r('width="250" height="232" style="position:absolute;left:835px;top:128px','width="270" height="250" style="position:absolute;left:405px;top:430px');
r('top:398px;text-align:center;font-size:190px','top:730px;text-align:center;font-size:168px');r('top:622px;text-align:center;font:500 62px G','top:940px;text-align:center;font:500 62px G');
r('top:796px;text-align:center;font-size:38px','top:1130px;text-align:center;font-size:40px');r('top:862px;text-align:center;font-size:52px','top:1200px;text-align:center;font-size:58px');
return s;}
