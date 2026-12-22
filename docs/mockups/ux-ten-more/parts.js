/* Drawing helpers shared by the mockups. No libraries.
   A mockup is plain HTML. data-go="x" moves it to state x, and
   data-in="x y" shows an element only in those states (page.js). */
const I={
music:'<circle cx="7" cy="17" r="3"/><circle cx="17" cy="15" r="3"/><path d="M10 17V5l10-2v12"/>',
list:'<path d="M4 6h11M4 12h11M4 18h7M17 18a2 2 0 1 0 4 0 2 2 0 0 0-4 0V9"/>',
search:'<circle cx="10" cy="10" r="6"/><path d="m20 20-5.5-5.5"/>',
imp:'<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>',
brush:'<path d="M20 4 9 14M9 14a3.5 3.5 0 0 0-5 3c0 2-1 3-1 3s7 1 8-3a3 3 0 0 0-2-3"/>',
mark:'<path d="M7 4h10v16l-5-4-5 4z"/>',metro:'<path d="M9 4h6l4 16H5zM12 16l6-9"/>',tools:'<path d="M4 7h16M4 12h16M4 17h16"/>',
dots:'<path d="M5 12h.01M12 12h.01M19 12h.01" stroke-width="3"/>',
grip:'<path d="M9 6h.01M15 6h.01M9 12h.01M15 12h.01M9 18h.01M15 18h.01" stroke-width="3"/>',
erase:'<path d="M19 20H9l-5-5L14 5l7 7-8 8M9 10l7 7"/>',text:'<path d="M5 6V4h14v2M12 4v16M9 20h6"/>',
shape:'<rect x="4" y="4" width="11" height="11" rx="1"/><circle cx="15" cy="15" r="5"/>',
sel:'<path d="M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4"/>',undo:'<path d="M9 14 4 9l5-5M4 9h10a5.5 5.5 0 0 1 0 11h-3"/>',
layers:'<path d="m12 4-8 4 8 4 8-4zM4 12l8 4 8-4M4 16l8 4 8-4"/>',ok:'<path d="m5 12 5 5L20 7"/>',x:'<path d="M18 6 6 18M6 6l12 12"/>',
down:'<path d="m6 9 6 6 6-6"/>',next:'<path d="m9 6 6 6-6 6"/>',file:'<path d="M14 3v5h5M7 3h7l5 5v13H7z"/>',swap:'<path d="M4 8h14l-4-4M20 16H6l4 4"/>',
eye:'<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
lock:'<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
stop:'<rect x="6" y="6" width="12" height="12" rx="2" fill="currentColor"/>',play:'<path d="M7 5v14l12-7z" fill="currentColor"/>',
pin:'<path d="M9 4h6l-1 6 3 3H7l3-3zM12 13v7"/>',note:'<path d="M5 4h14v10l-5 6H5zM14 20v-6h5"/>',clock:'<circle cx="12" cy="12" r="8"/><path d="M12 7v5l3 2"/>',
pen:'<path d="m4 20 1-5L16 4l4 4L9 19z"/>',plus:'<path d="M12 5v14M5 12h14"/>',
share:'<circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="6" r="2.5"/><circle cx="18" cy="18" r="2.5"/><path d="m8.3 11 7.4-4M8.3 13l7.4 4"/>',
trash:'<path d="M4 7h16M6 7l1 13h10l1-13M9 7V4h6v3"/>',warn:'<path d="M12 4 3 20h18zM12 10v4M12 17h.01"/>'};
const ic=(n,s='')=>`<svg class="i" viewBox="0 0 24 24" aria-hidden="true" style="${s}">${I[n]}</svg>`;

/* Minuet in G, bars 1-8: [steps above G4, beats]. */
const TUNE=[[[4,1],[0,.5],[1,.5],[2,.5],[3,.5]],[[4,1],[0,1],[0,1]],[[5,1],[3,.5],[4,.5],[5,.5],[6,.5]],[[7,1],[0,1],[0,1]],
[[3,1],[4,.5],[3,.5],[2,.5],[1,.5]],[[2,1],[3,.5],[2,.5],[1,.5],[0,.5]],[[-1,1],[0,.5],[1,.5],[2,.5],[0,.5]],[[1,3]]];
const system=(y,from)=>{
 const g=5,X0=14,X1=306,k='#22232a',x=X0+38,bw=(X1-x)/4;
 let s='';
 for(let i=0;i<5;i++)s+=`<path d="M${X0} ${y+i*g}H${X1}" stroke="${k}" stroke-width=".6"/>`;
 s+=`<text x="${X0+2}" y="${y+18}" font-size="25" font-family="Segoe UI Symbol,Apple Symbols,Noto Music,serif" fill="${k}">𝄞</text>`;
 for(let b=0;b<4;b++){
  let t=0;const run=[],bx=x+b*bw;
  for(const [p,d] of TUNE[(from+b)%8]){
   const nx=bx+8+t/3*(bw-8),ny=y+4*g-(p+2)*g/2;t+=d;
   s+=`<ellipse cx="${nx}" cy="${ny}" rx="3.1" ry="2.3" transform="rotate(-20 ${nx} ${ny})" ${d==3?`fill="none" stroke="${k}" stroke-width="1.2"`:`fill="${k}"`}/>`;
   if(d==.5)run.push([nx,ny]);else s+=`<path d="M${nx+2.7} ${ny}v-15" stroke="${k}" stroke-width=".8"/>`}
  if(run.length){const top=Math.min(...run.map(r=>r[1]))-15;
   s+=run.map(r=>`<path d="M${r[0]+2.7} ${r[1]}V${top}" stroke="${k}" stroke-width=".8"/>`).join('')+`<path d="M${run[0][0]+2.3} ${top}H${run.at(-1)[0]+3.1}" stroke="${k}" stroke-width="2.6"/>`}
  s+=`<path d="M${bx+bw} ${y}v${4*g}" stroke="${k}" stroke-width=".7"/>`}
 return s};
const hw=(x,y,t,c,z=17)=>`<text x="${x}" y="${y}" font-family="Caveat,Segoe Print,cursive" font-size="${z}" fill="${c}">${t}</text>`;
/* Three layers of markings. */
const INK={
fing:`<g class="fing">${[[60,'5'],[126,'3'],[190,'4'],[254,'1']].map(([x,t])=>hw(x,58,t,'#1f5fbf')).join('')}${[[60,'2'],[190,'4']].map(([x,t])=>hw(x,204,t,'#1f5fbf')).join('')}</g>`,
teach:`<g class="teach" fill="none" stroke="#cf2f47" stroke-width="1.6"><path d="M178 131c20-14 62-12 66 6s-20 25-44 24-38-19-22-30z"/><g stroke="none">${hw(180,122,'too fast again!','#cf2f47')}${hw(18,274,'Mum: ask about fees','#cf2f47')}</g></g>`,
perf:`<g class="perf" fill="none" stroke="#3d3f47" stroke-width="1.4"><path d="M150 238l58-5M150 238l58 5"/><g stroke="none">${hw(262,180,'breathe','#3d3f47')}</g></g>`};
const sheet=(o={})=>`<svg viewBox="0 0 320 430" preserveAspectRatio="xMidYMin slice" role="img" aria-label="A page of music"><rect width="320" height="430" fill="${o.bg||'#fdfcf8'}"/><g ${o.old?'transform="rotate(-1.3 160 200)"':''}><text x="160" y="26" text-anchor="middle" font-family="EB Garamond,Georgia,serif" font-weight="600" font-size="15" fill="#22232a">${o.t||'Minuet in G'}</text>${[62,135,208,281,354].map((y,i)=>system(y,i%2*4)).join('')}</g><g style="${o.is||''}">${(o.ink||[]).map(k=>INK[k]).join('')}</g></svg>`;
const paper=(pos,o)=>`<div class="paper" style="${pos}">${sheet(o)}</div>`;
const cov=(o={})=>`<div class="cov">${sheet(o)}</div>`;
const full='left:50%;width:300px;margin-left:-150px;top:0;height:404px';
const under='left:50%;width:300px;margin-left:-150px;top:50px;height:404px';

const bar=(title,o={})=>`<div class="bar">${['music','list','search'].map((n,i)=>`<span class="ib ${o.on===i?'on':''}">${ic(n)}</span>`).join('')}${o.imp||`<span class="ib">${ic('imp')}</span>`}<span class="ttl">${title}</span><span class="ib">${ic('brush')}</span><span class="ib">${ic('mark')}</span>${o.prac||`<span class="ib">${ic('metro')}</span>`}<span class="ib">${ic('tools')}</span></div>`;
/* A dark panel at [pos], or filling the screen when pos is empty. */
const pop=(pos,html)=>`<div class="pop ${pos?'':'in'}" style="${pos}">${html}</div>`;
const go=(to,html,cls='btn',extra='')=>`<button type="button" class="${cls}" data-go="${to}" ${extra}>${html}</button>`;
const at=(states,html)=>`<div class="c" data-in="${states}">${html}</div>`;
const hd=(t,end='')=>`<div class="hd"><span>${t}</span><span class="sp"></span>${end}</div>`;
const row=(lead,t,sub,end='',cls='')=>`<div class="r ${cls}">${lead}<div class="g">${t}${sub?`<small>${sub}</small>`:''}</div>${end}</div>`;
const ck=(t,on=true,end='',tag='')=>`<button type="button" role="checkbox" aria-checked="${on}" class="r ck" ${tag?`data-t="${tag}"`:''}><span class="bx">${ic('ok')}</span><span class="g">${t}</span>${end}</button>`;
const sw=(on,name)=>`<button type="button" role="switch" aria-checked="${on}" class="sw" aria-label="${name}"></button>`;
/* A name, or [name, state it goes to]. */
const seg=(a,on=0,ring=-1)=>`<div class="seg">${a.map((t,i)=>`<button type="button" class="${i==on?'on':''} ${i==ring?'hint':''}" ${Array.isArray(t)?`data-go="${t[1]}"`:''}>${Array.isArray(t)?t[0]:t}</button>`).join('')}</div>`;
const step=(n,d,u)=>`<div class="stp"><button type="button" data-d="${-d}" aria-label="Less">−</button><b data-n="${n}" data-u="${u}">${n} ${u}</b><button type="button" data-d="${d}" aria-label="More">+</button></div>`;
const toast=(t,b='')=>`<div class="toast"><span>${t}</span>${b}</div>`;
/* The markup rail: tag sits on the pen in hand; mid, more and done replace parts. */
const rail=(o={})=>`<div class="rail"><span class="t" style="width:16px;color:var(--t4)">${ic('grip','width:13px')}</span>${['#8a8c94','#cf2f47','#1f5fbf'].map((p,i)=>`<span class="t ${i==1?'on':''}" style="width:20px;position:relative"><span class="pen" style="--p:${p}"></span>${i==1&&o.tag||''}</span>`).join('')}<hr>${['erase','shape','text','sel'].map(n=>`<span class="t">${ic(n)}</span>`).join('')}<hr>${o.mid||''}<span class="t">${ic('undo')}</span>${o.more||`<span class="t">${ic('dots')}</span>`}${o.done||`<span class="dn">${ic('ok')}</span>`}</div>`;
const P=[];
