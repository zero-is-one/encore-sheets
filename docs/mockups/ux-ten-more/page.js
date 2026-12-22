/* Builds the page from P and makes the mockups react. */
const $=s=>document.querySelector(s),L='ABCDE',KEY='encore-ux-ten-more';
let saved=[];try{saved=JSON.parse(localStorage[KEY]||'[]')}catch{}
const card=(m,id,n)=>`<article class="card ${id?'':'now'}"><div class="txt"><h3>${id?`<b>${L[n]}</b>${m.t}`:'Today'}</h3><p>${m.d}</p>${m.cost?`<p class="cost">Trade-off: ${m.cost}</p>`:''}</div><div class="scr" role="group" aria-label="Mockup: ${id?m.t:'today'}" style="${m.s||''}" data-s="0">${m.h}</div><div class="foot">${id?`<label><input type="checkbox" id="pick-${id}" value="${id}" ${saved.includes(id)?'checked':''}>Pick ${id}</label>`:''}<button type="button" data-again hidden>Start again</button></div></article>`;
$('#toc').innerHTML=P.map((p,i)=>`<a href="#p${i+1}"><b>${i+1}</b>${p.t}</a>`).join('');
$('#all').innerHTML=P.map((p,i)=>`<section class="prob" id="p${i+1}"><h2><b>${i+1}</b>${p.t}</h2><p>${p.why}</p><p class="rec">${p.rec}</p><p class="src">In the code: ${p.src.map(s=>`<code>${s}</code>`).join(', ')}</p><div class="grid">${card(p.now,'')}${p.o.map((o,n)=>card(o,`${i+1}${L[n]}`,n)).join('')}</div></section>`).join('');

const show=(scr,s)=>{scr.dataset.s=s;scr.querySelectorAll('[data-in]').forEach(e=>e.hidden=!e.dataset.in.split(' ').includes(s))};
const again=scr=>scr.closest('.card').querySelector('[data-again]');
const fresh=new Map();
document.querySelectorAll('.scr').forEach(scr=>{show(scr,'0');fresh.set(scr,[scr.innerHTML,scr.getAttribute('style')])});
$('#all').addEventListener('click',e=>{
 const b=e.target.closest('button');if(!b)return;
 if('again' in b.dataset){
  const scr=b.closest('.card').querySelector('.scr'),[h,st]=fresh.get(scr);
  scr.className='scr';scr.innerHTML=h;scr.setAttribute('style',st);show(scr,'0');b.hidden=true;return}
 const scr=b.closest('.scr');if(!scr)return;
 let did=true;
 if(b.matches('[role=switch],[role=checkbox]')){
  const on=b.getAttribute('aria-checked')!='true';b.setAttribute('aria-checked',on);
  if(b.dataset.t)scr.classList.toggle('no-'+b.dataset.t,!on)}
 else if(b.dataset.d){
  const n=b.parentElement.querySelector('[data-n]');
  n.dataset.n=Math.max(1,+n.dataset.n+ +b.dataset.d);n.textContent=`${n.dataset.n} ${n.dataset.u}`;
  scr.querySelectorAll("[data-m]").forEach(m=>m.textContent=n.dataset.n+"m")}
 else if(b.parentElement.matches('.seg'))[...b.parentElement.children].forEach(x=>x.classList.toggle('on',x==b));
 else did=!!b.dataset.go;
 if(b.dataset.go){
  show(scr,b.dataset.go);
  // The button left with its screen: keyboard focus moves to the next one.
  if(!b.offsetParent)[...scr.querySelectorAll('button[data-go]')].find(x=>x.offsetParent)?.focus({preventScroll:true})}
 if(did)again(scr).hidden=false});
$('#all').addEventListener('input',e=>{
 const r=e.target;if(r.type!='range')return;
 const scr=r.closest('.scr');scr.style.setProperty('--v',r.value);scr.querySelector('[data-out]').textContent=r.value;again(scr).hidden=false});

const boxes=[...document.querySelectorAll('.foot input')];
const picked=()=>boxes.filter(b=>b.checked).map(b=>b.value);
const count=()=>{
 const n=picked();
 boxes.forEach(b=>b.closest('.card').classList.toggle('on',b.checked));
 $('#count').textContent=n.length?`Picked: ${n.join(', ')}`:'Nothing picked yet';
 try{localStorage[KEY]=JSON.stringify(n)}catch{}};
boxes.forEach(b=>b.onchange=count);count();
$('#copy').onclick=async()=>{
 const text=picked().map(id=>{const p=P[parseInt(id)-1];return `${id}: ${p.t} → ${p.o[L.indexOf(id.at(-1))].t}`}).join('\n')||'No picks yet';
 try{await navigator.clipboard.writeText(text);$('#copy').textContent='Copied'}catch{$('#count').textContent=text}
 setTimeout(()=>$('#copy').textContent='Copy my picks',1600)};
