/* Five designs for the eraser's icons and menu. Everything here is drawn
   for this page. body[data-only="n"] shows one design. */
const MODES=['drag','box','tap'],NAME={drag:'Drag across',box:'Draw a box',tap:'Tap'};
const HINT={drag:'Rubs out what it passes over',box:'Everything the box touches goes',tap:'Takes the whole marking'};
const SIZES=['Small','Medium','Large','Extra large'],REACH=[5.6,10.5,21,35],DOT=[8,14,22,30];

/* ---------- icons, on a 24 grid ---------- */
const ic=(body,z=22,w=1.8)=>`<svg width="${z}" height="${z}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`;
/* A tipped block; its rubbing end (bottom left) is solid. */
const block=(cx,cy,k,w=1.8)=>`<g transform="translate(${cx} ${cy}) rotate(-45) scale(${k})" stroke-width="${w/k}"><rect x="-8" y="-4.6" width="16" height="9.2" rx="1.8"/><path d="M-2 -4.6V4.6H-6.2A1.8 1.8 0 0 1 -8 2.8V-2.8A1.8 1.8 0 0 1 -6.2 -4.6z" fill="currentColor"/></g>`;
const corners='<path d="M2 6.500V4a2 2 0 0 1 2-2h2.500M17.500 2H20a2 2 0 0 1 2 2v2.500M22 17.500V20a2 2 0 0 1-2 2h-2.500M6.500 22H4a2 2 0 0 1-2-2v-2.500"/>';
const ICON=[
 /* 1 eraser at work */
 (m,_,z)=>ic({drag:block(13,9.500,.94)+'<path d="M12 21.500h9.500"/>',box:corners+block(12,12,.62),tap:block(14.2,9.800,.86)+'<path d="M2.200 13.800l1.600.6M4 20.500l1.500-1.500M10 22l-.5-1.800"/>'}[m],z),
 /* 2 what happens to the marking */
 (m,_,z)=>ic({drag:'<path d="M1.800 14.500C3 10.500 4.700 9.500 6.200 11M17.800 13c1.500 1.500 3.200.5 4.400-3.500"/><circle cx="12" cy="12" r="4.200"/>',box:'<rect x="2.500" y="2.500" width="19" height="19" rx="2.500" stroke-dasharray="3.700 3.540" stroke-dashoffset="1.800"/><path d="M8.800 8.800l6.400 6.400M15.200 8.800l-6.400 6.400"/>',tap:'<path d="M2 9C6 2.500 14 2.500 18 8"/><circle cx="14" cy="15.500" r="2" fill="currentColor"/><path d="M8.600 18.500a6.200 6.200 0 1 1 10.800 0"/>'}[m],z),
 /* 3 one block, three outlines */
 (m,_,z)=>ic(`<g transform="translate(12 12) rotate(-45)">${{drag:'<rect x="-10" y="-6" width="20" height="12" rx="2.400"/><path d="M-1.500 -6V6H-7.600A2.400 2.400 0 0 1 -10 3.600V-3.600A2.400 2.400 0 0 1 -7.600 -6z" fill="currentColor"/>',box:'<rect x="-10" y="-6" width="20" height="12" rx="2.400" stroke-dasharray="3.600 3.320" stroke-dashoffset="1.500"/>',tap:'<rect x="-10" y="-6" width="20" height="12" rx="2.400"/><circle r="2.300" fill="currentColor" stroke="none"/>'}[m]}</g>`,z),
 /* 4 the rubber itself, side-on, beside the pens */
 (m,s,z=22)=>real(m,s,z*1.55),
 /* 5 solid */
 (m,_,z)=>ic(m=='box'?corners+solid(12,12,.66):solid(12.500,9.500,1)+'<path d="M11.500 21.800h10" stroke-width="2"/>',z)];
const solid=(x,y,k)=>`<g transform="translate(${x} ${y}) rotate(-45) scale(${k})" fill="currentColor" stroke="none"><path d="M-1 -5.200H7A2 2 0 0 1 9 -3.200V3.200A2 2 0 0 1 7 5.200H-1z"/><path d="M-2.800 -5.200H-7A2 2 0 0 0 -9 -3.200V3.200A2 2 0 0 0 -7 5.200H-2.800z" opacity=".6"/></g>`;
/* Sleeve above, pink rubber below; as wide as it rubs. 30 x 34 grid. */
function real(m,s,h=34){const w=m=='drag'?[7,11,16,22][s]:11,x=15-w/2,y=m=='drag'?0:-5;
 const tip=m=='box'?'<rect x="3" y="18.500" width="24" height="14" rx="2" fill="none" stroke="#fff" stroke-width="1.700" stroke-dasharray="3.300 2.700"/>':m=='tap'?'<path d="M6 31.500a9.500 5 0 0 1 3-5M24 31.500a9.500 5 0 0 0-3-5" fill="none" stroke="#fff" stroke-width="1.700" stroke-linecap="round"/><circle cx="15" cy="31" r="1.900" fill="#fff"/>':'';
 return `<svg width="${h*30/34}" height="${h}" viewBox="0 0 30 34">${m=='box'?tip:''}<g transform="translate(0 ${y})"><path d="M${x} 18h${w}v11.500a2.500 2.500 0 0 1-2.500 2.500h${-(w-5)}a2.500 2.500 0 0 1-2.500-2.500z" fill="#F29A9F"/><path d="M${x+w*.68} 18h${w*.32}v11.500a2.500 2.500 0 0 1-2.500 2.500h${-(w*.32-2.500)}z" fill="#D97A82"/><path d="M${x} ${m=='drag'?3:7}h${w}v17H${x}z" fill="#E9EBF0" transform="${m=='drag'?'':'translate(0 -2)'}"/><path d="M${x} 10.500h${w}v5H${x}z" fill="#4C7FD9"/><path d="M${x} ${m=='drag'?18.500:20}h${w}" stroke="#A8ADB8" stroke-width="1.400"/></g>${m=='tap'?tip:''}</svg>`}
const trash=(z=20)=>ic('<path d="M4 6.500h16M9 6.500V4h6v2.500M6 6.500l1 13.500h10l1-13.500M10 11v5M14 11v5"/>',z);
const pen=(c,flat)=>`<svg width="14" height="34" viewBox="0 0 14 34" opacity=".85"><path d="M1 1h12v${flat?20:17}H1z" fill="${c}" stroke="#fdfcf8" stroke-opacity=".7" stroke-width=".7"/>${flat?`<path d="M2.500 21h9v4h-9z" fill="#ddd"/><path d="M4 25h6v7l-6-2z" fill="${c}"/>`:`<path d="M1 18h12l-4 9H5z" fill="#EBD3A6"/><path d="M5 27h4l-1.300 5.500h-1.400z" fill="${c}" stroke="#fdfcf8" stroke-opacity=".7" stroke-width=".5"/>`}</svg>`;

/* ---------- page and markings ---------- */
const staff=(y,w,x0)=>{let s='';for(let i=0;i<5;i++)s+=`<path d="M${x0} ${y+i*8}H${w-x0}" stroke="#666" stroke-width=".8"/>`;const n=Math.floor((w-2*x0)/46);for(let i=0;i<n;i++){const x=x0+30+i*46,v=[3,4,5,3,2,4,6,5,4,2,1,3][(i+(y>>4))%12],c=y+32-v*4;s+=`<ellipse cx="${x}" cy="${c}" rx="5" ry="3.700" transform="rotate(-20 ${x} ${c})" fill="#111"/><path d="M${x+4.600} ${c-1}v-25" stroke="#111" stroke-width="1.200"/>`;if(i%4==3)s+=`<path d="M${x+23} ${y}v32" stroke="#333"/>`}return s};
const path=(f,n=90)=>[...Array(n+1)].map((_,i)=>f(i/n));
const ring=(x,y,a,b)=>path(t=>[x+a*Math.cos(t*6.4-1),y+b*Math.sin(t*6.4-1)]);
const arc=(x,y,w,h)=>path(t=>[x+w*t,y-h*4*t*(1-t)]);
const wave=(x,y,w,h)=>path(t=>[x+w*t,y+h*Math.sin(t*19)]);
const line=(...p)=>p.slice(1).flatMap((b,i)=>path(t=>[p[i][0]+(b[0]-p[i][0])*t,p[i][1]+(b[1]-p[i][1])*t],40));
const R='#DC2626',B='#2563EB',T='#0F9F8F',Y='#FACC15';
const st=(p,c=R,w=3,o=1)=>({p,c,w,o}),tx=(t,x,y,c=B,w=40)=>({t,x,y,c,bw:w});
const PAGE=()=>[st(line([44,124],[178,124]),Y,24,.5),st(ring(104,236,32,28)),st(arc(34,322,150,24),B),tx('rit.',52,94,R,32),st(wave(548,134,120,9)),st(ring(606,236,38,30),B),st(line([520,344],[660,330]),Y,24,.5),tx('breathe',566,296,T,62),st(line([552,420],[562,432],[584,406]),T,4),st(wave(48,428,130,8),R),st(arc(250,418,190,22),R),tx('watch!',316,444,B,54)];
const TRY=()=>[st(line([18,62],[80,62]),Y,20,.5),st(wave(96,50,74,11)),st(ring(206,54,22,24),B),tx('rit.',243,30,R,24)];
const draw=i=>i.t?`<text x="${i.x}" y="${i.y}" fill="${i.c}" style="font:italic 600 20px Georgia,serif">${i.t}</text>`:`<path d="M${i.p.map(q=>q.map(v=>v.toFixed(1)).join(' ')).join('L')}" fill="none" stroke="${i.c}" stroke-width="${i.w}" stroke-opacity="${i.o}" stroke-linejoin="round" stroke-linecap="${i.o<1?'butt':'round'}" style="${i.o<1?'mix-blend-mode:multiply':''}"/>`;
const pts=i=>i.t?path(t=>[i.x+i.bw*t,i.y-6],20):i.p;
const near=(i,x,y,r)=>pts(i).some(q=>Math.hypot(q[0]-x,q[1]-y)<r+(i.t?9:i.w/2));
const rub=(list,x,y,r)=>list.flatMap(i=>{if(!near(i,x,y,r))return[i];if(i.t)return[];const out=[];let run=[];for(const q of i.p){if(Math.hypot(q[0]-x,q[1]-y)<r+i.w/2){if(run.length>1)out.push({...i,p:run});run=[]}else run.push(q)}if(run.length>1)out.push({...i,p:run});return out});

/* ---------- menus ---------- */
const dots=s=>`<div class="dots ${s.mode=='drag'?'':'off'}">${SIZES.map((n,i)=>`<button data-size="${i}" class="${s.size==i?'on':''}" aria-pressed="${s.size==i}" title="${n}" aria-label="${n}" ${s.mode=='drag'?'':'disabled'}><i style="width:${DOT[i]}px;height:${DOT[i]}px"></i></button>`).join('')}</div>`;
const gone=s=>s.items.length?'':'disabled';
const clearRow=s=>`<button class="row clear" data-clear ${gone(s)}>${trash()}Clear page</button>`;
const seg=(s,modes,k,side)=>`<div class="seg ${side?'side':''}">${modes.map(m=>`<button data-mode="${m}" class="${s.mode==m?'on':''}" aria-pressed="${s.mode==m}">${ICON[k](m,s.size,side?20:24)}${NAME[m]}</button>`).join('')}</div>`;
const tile=(on,d,pic,t,c='')=>`<button class="tile ${on?'on':''} ${c}" ${d}>${pic}${t}</button>`;
const D=[
{name:'1. Named list',desc:'Each way of erasing is a row with the same icon the bar shows, so the menu teaches the icon. Sizes sit inside Drag across, the only one that uses them.',trade:'Icons: a big eraser doing its job, with no badge. It leaves a line behind, sits inside a frame, or taps. It is a tall menu, as tall as the one you have now.',
 menu:s=>MODES.map(m=>`<div class="${s.mode==m?'lit':''}"><button class="row" data-mode="${m}" aria-pressed="${s.mode==m}">${ICON[0](m,s.size,24)}<span><b style="color:${s.mode==m?'var(--amber)':'#fff'}">${NAME[m]}</b>${HINT[m]}</span></button>${m=='drag'&&s.mode==m?dots(s):''}</div>`).join('')+'<div class="hr"></div>'+clearRow(s)},
{name:'2. Try it',desc:'The strip of music at the top is real: rub on it to feel the eraser and its size before touching your own page. It mends itself. Same family as the sample in the Shapes menu.',trade:'Icons: no eraser at all, only what happens to a marking. They read well side by side, but the bar no longer shows an object called an eraser.',
 menu:s=>`<div class="paper"><svg data-try viewBox="0 0 280 96" role="img" aria-label="Practice strip. Try the eraser here.">${staff(34,280,0)}<g class="ink"></g><g class="over"></g></svg></div>${seg(s,MODES,1)}<div class="lab">Size</div>${dots(s)}<div class="hr"></div>${clearRow(s)}`},
{name:'3. One-row strip',desc:'Everything in one line, like the strip your pens open: how it erases, how wide, and Clear page. It covers the least music.',trade:'Icons: one block whose outline changes. Solid end for rubbing, dashed for a box, a dot for a tap. No words, so names only show on hover or a long press.',strip:1,
 menu:s=>MODES.map(m=>`<button class="b ${s.mode==m?'on':''}" data-mode="${m}" title="${NAME[m]}" aria-label="${NAME[m]}" aria-pressed="${s.mode==m}">${ICON[2](m,s.size,22)}</button>`).join('')+'<u></u>'+dots(s)+`<u></u><button class="b clear" data-clear title="Clear page" aria-label="Clear page" ${gone(s)}>${trash()}</button>`},
{name:'4. Shelf of erasers',desc:'You pick an eraser, not a setting. The four sizes are four rubbers of different widths, and box and tap sit next to them. One tap chooses everything.',trade:'Icons: the rubber drawn side-on like the saved pens, as wide as it rubs. The bar shows the size as well as the way it erases. It is the only tool besides the pens with color.',
 menu:s=>`<div class="shelf">${SIZES.map((n,i)=>tile(s.mode=='drag'&&s.size==i,`data-mode="drag" data-size="${i}"`,real('drag',i,42),n)).join('')}</div><div class="shelf three" style="margin-top:6px">${tile(s.mode=='box','data-mode="box"',real('box',1,42),NAME.box)}${tile(s.mode=='tap','data-mode="tap"',real('tap',1,42),NAME.tap)}${tile(0,`data-clear ${gone(s)}`,trash(26),'Clear page','clear')}</div>`},
{name:'5. One eraser, fewer choices',desc:'Rubbing and tapping become one eraser: drag to rub, tap a marking to take all of it. The menu only asks box or not, and the circle on the music shows the true size.',trade:'Icons: solid, the boldest of the five at bar size, and only two to learn. This changes how it works: today a tap while rubbing makes a small hole. Any size is possible, not just four.',two:1,
 menu:s=>`<div class="paper"><svg viewBox="0 0 280 84">${staff(26,280,0)}${s.mode=='drag'?`<circle cx="140" cy="42" r="${s.r}" fill="#f5b841" fill-opacity=".35" stroke="#15161b" stroke-width="1.500"/>`:'<rect x="62" y="10" width="156" height="64" rx="4" fill="#f5b841" fill-opacity=".18" stroke="#15161b" stroke-width="1.500" stroke-dasharray="6 5"/>'}</svg></div>${seg(s,['drag','box'],4,1)}<div class="slide ${s.mode=='drag'?'':'off'}"><button data-step="-2" aria-label="Smaller">−</button><input type="range" min="4" max="40" step="1" value="${s.r}" aria-label="Size" ${s.mode=='drag'?'':'disabled'}><button data-step="2" aria-label="Bigger">+</button></div><div class="tips">${s.mode=='drag'?'<b>Drag</b><span>rubs out what it passes over</span><b>Tap</b><span>takes the whole marking</span>':'<b>Drag</b><span>everything the box touches goes</span><b>Tap</b><span>takes the whole marking</span>'}</div><div class="hr"></div>${clearRow(s)}`}];

/* ---------- wiring ---------- */
const only=document.body.dataset.only,main=document.querySelector('main');
D.forEach((d,k)=>{if(only&&+only!=k+1)return;
 const s={mode:'drag',size:1,r:REACH[1],items:PAGE(),past:[],next:[],open:true};
 const el=document.createElement('section');main.append(el);const modes=d.two?['drag','box']:MODES;
 el.innerHTML=`<h2>${d.name}</h2><p>${d.desc}</p><div class="icons" ${d.two?'style="grid-template-columns:1fr 1fr"':''}></div><div class="stage"><svg class="page" viewBox="0 0 700 470" role="img" aria-label="Page of music with markings to erase">${[108,206,304,402].map(y=>staff(y,700,24)).join('')}<g class="ink"></g><g class="over"></g></svg><div class="rail frost"></div><div class="menu frost ${d.strip?'strip':''}"></div></div><p class="trade">${d.trade}</p>`;
 const $=q=>el.querySelector(q),stage=$('.stage'),page=$('.page'),menu=$('.menu');
 const surf={svg:page,get:()=>s.items,put:v=>s.items=v};let trial=TRY(),mend;
 const ink=(svg,list)=>svg.querySelector('.ink').innerHTML=list.map(draw).join('');
 function render(){stage.classList.toggle('open',s.open);
  $('.icons').innerHTML=modes.map(m=>`<button data-mode="${m}" class="${s.mode==m?'on':''}" aria-pressed="${s.mode==m}">${ICON[k](m,s.size,52)}${ICON[k](m,s.size,22)}${d.two&&m=='drag'?'Rub and tap':NAME[m]}</button>`).join('');
  $('.rail').innerHTML=`<span class="b grip opt">${ic('<path d="M9 6v.01M9 12v.01M9 18v.01M15 6v.01M15 12v.01M15 18v.01"/>',18,2.600)}</span><span class="b pen">${pen('#1c1d22')}</span><span class="b pen">${pen(R)}</span><span class="b pen opt">${pen(Y,1)}</span><u></u><button class="b tool" data-open title="Eraser options" aria-label="Eraser options" aria-expanded="${s.open}">${ICON[k](s.mode,s.size,22)}<span class="handle">${ic('<path d="M6 9l6 6 6-6"/>',13,2.600)}</span></button><span class="b opt">${ic('<path d="M12 3l4.500 7.500h-9z"/><circle cx="7" cy="17" r="3.500"/><path d="M14 14h6.500v6.500H14z"/>',20)}</span><span class="b opt">${ic('<path d="M5 7V5h14v2M12 5v14M9.500 19h5"/>',20)}</span><span class="b opt">${ic('<path d="M5 4l14 6-6 2.500L10.500 19z"/>',20)}</span><u></u><button class="b" data-undo ${s.past.length?'':'disabled'} title="Undo" aria-label="Undo">${ic('<path d="M8 5L4 9l4 4M4 9h10a5 5 0 0 1 0 10h-3"/>',20)}</button><button class="b opt" data-redo ${s.next.length?'':'disabled'} title="Redo" aria-label="Redo">${ic('<path d="M16 5l4 4-4 4M20 9H10a5 5 0 0 0 0 10h3"/>',20)}</button><u></u><span class="b done">${ic('<path d="M5 12.500l4.500 4.500L19 7.500"/>',22,2.200)}</span>`;
  menu.innerHTML=d.menu(s);ink(page,s.items);const t=menu.querySelector('[data-try]');if(t)ink(t,trial);
  const b=$('.tool').getBoundingClientRect(),r=stage.getBoundingClientRect(),w=menu.offsetWidth;
  menu.style.left=Math.max(8,Math.min(r.width-w-8,b.left-r.left+20-w/2))+'px'}
 const commit=before=>{if(before!==s.items){s.past.push(before);s.next=[]}};
 el.addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;const q=b.dataset;
  if(q.mode)s.mode=q.mode;if(q.size){s.size=+q.size;s.r=REACH[s.size]}
  if(q.step)s.r=Math.max(4,Math.min(40,s.r+ +q.step));
  if('open'in q)s.open=!s.open;
  if('clear'in q){s.past.push(s.items);s.next=[];s.items=[]}
  if('undo'in q){s.next.push(s.items);s.items=s.past.pop()}
  if('redo'in q){s.past.push(s.items);s.items=s.next.pop()}
  const sel=b.closest('.menu')&&Object.keys(q)[0];render();
  if(sel){const v=q[sel],n=menu.querySelector(`[data-${sel}="${v}"]`+(sel=='mode'&&q.size?`[data-size="${q.size}"]`:''));n&&n.focus({preventScroll:true})}});
 el.addEventListener('input',e=>{if(e.target.type=='range'){s.r=+e.target.value;menu.querySelector('circle').setAttribute('r',s.r)}});
 let go=null;
 const at=(svg,e)=>{const r=svg.getBoundingClientRect(),v=svg.viewBox.baseVal;return[(e.clientX-r.left)*v.width/r.width,(e.clientY-r.top)*v.height/r.height]};
 const show=()=>{const o=go.svg.querySelector('.over'),[x,y]=go.to,[a,b]=go.from;o.innerHTML=s.mode=='drag'?`<circle cx="${x}" cy="${y}" r="${s.r}" fill="#f5b841" fill-opacity=".3" stroke="#15161b" stroke-width="1.200"/>`:s.mode=='box'?`<rect x="${Math.min(a,x)}" y="${Math.min(b,y)}" width="${Math.abs(x-a)}" height="${Math.abs(y-b)}" rx="3" fill="#f5b841" fill-opacity=".15" stroke="#15161b" stroke-width="1.500" stroke-dasharray="6 5"/>`:''};
 const wipe=(a,b)=>{const n=Math.max(1,Math.ceil(Math.hypot(b[0]-a[0],b[1]-a[1])/(s.r/2)));let l=go.get();for(let i=1;i<=n;i++){const nl=rub(l,a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n,s.r);if(nl.length!=l.length||nl.some((v,j)=>v!==l[j]))l=nl}go.put(l);ink(go.svg,l)};
 el.addEventListener('pointerdown',e=>{const t=e.target.closest('svg.page,svg[data-try]');if(!t)return;e.preventDefault();t.setPointerCapture(e.pointerId);
  const p=at(t,e);go={svg:t,from:p,to:p,before:s.items,...(t==page?{get:surf.get,put:surf.put}:{get:()=>trial,put:v=>trial=v})};
  if(t==page&&s.open){s.open=false;stage.classList.remove('open')}else clearTimeout(mend);
  if(s.mode=='drag'&&!d.two)wipe(p,p);show()});
 el.addEventListener('pointermove',e=>{if(!go)return;const p=at(go.svg,e);if(d.two&&!go.moved&&Math.hypot(p[0]-go.from[0],p[1]-go.from[1])<5)return;go.moved=1;if(s.mode=='drag')wipe(go.to,p);go.to=p;show()});
 const end=e=>{if(!go)return;const[a,b]=go.from,[x,y]=go.to,l=go.get();
  if(s.mode=='tap'||(d.two&&!go.moved)){for(let i=l.length-1;i>=0;i--)if(near(l[i],a,b,9)){go.put(l.filter((_,j)=>j!=i));break}}
  else if(s.mode=='box'&&go.moved){const n=l.filter(i=>!pts(i).some(q=>q[0]>=Math.min(a,x)&&q[0]<=Math.max(a,x)&&q[1]>=Math.min(b,y)&&q[1]<=Math.max(b,y)));if(n.length!=l.length)go.put(n)}
  go.svg.querySelector('.over').innerHTML='';const main=go.svg==page;ink(go.svg,go.get());if(main){commit(go.before);render()}else mend=setTimeout(()=>{trial=TRY();const t=menu.querySelector('[data-try]');t&&ink(t,trial)},1600);go=null};
 el.addEventListener('pointerup',end);el.addEventListener('pointercancel',end);
 addEventListener('resize',render);render()});
