// Couperin, Les Barricades Mystérieuses, the rondeau. Notes read from the 1888
// Augener print edited by Brahms and Chrysander (public domain).
// Writes notes.json: [key, beat, length in beats, velocity].
import fs from 'fs';
const S={C:0,D:2,E:3,F:5,G:7,A:9,B:10}; // B and E are flat
const k=s=>S[s[0]]+12*(+s[1]+1);
// Each note: place in the bar in eighths, pitch, length in eighths (ties added up).
const bar0='1B3:2 2D4:3 3B3:4 5C4:3 6F4:3 7A3:2 | 2B2:2 4F3:6 6F2:2';
const b1='1B3:2 2D4:3 3B3:4 5C4:3 6F4:3 7A3:2 | 0B2:4 2F3:4 4F2:4 6E3:4';
const b2='1A3:2 2B3:4 3G3:2 5F3:3 6B3:1 7A3:1 | 0G2:4 2D3:4 4D2:4 6D3:4';
const b3='0G3:3 1B3:1 2E4:3 3G3:1 4A3:1 5E4:1 6D4:1~ 7C4:1 | 0E2:4 2C3:4 4F2:4 6F3:4';
const b4='0D4:1 1B3:2 2D4:3 3B3:4 5C4:3 6F4:3 7A3:2 | 0B2:4 2F3:4 4F2:4 6F3:4';
const b7='0G3:3 1A3:1 2B3:4 3F3:2 5F3:4 6B3:1 7A3:1 | 0E2:4 2C3:4 4F2:4 6E3:2';
const b8='0B3:1~ 1B3:2 2D4:3 3B3:4 5C4:3 6F4:3 7A3:2 | 0B2:4 0D3:2 2F3:4 4F2:4 6F3:4';
const form=[bar0,b1,b2,b3,b4,b1,b2,b7,b8,b1,b2,b7,b8];
// How loud each bar is: phrases rise and settle, the last one eases away.
const swell=[-5,-2,2,3,0,3,4,1,0,4,5,2,-4];
const N=[],at=(b,e)=>b*4+Math.floor(e/2)+(e%2?.53:0); // off-beats a touch late
form.forEach((s,b)=>s.split('|').forEach((part,low)=>part.trim().split(/\s+/).forEach(w=>{
 const[,e,p,d,orn]=/^(\d)([A-G]\d):(\d)(~?)$/.exec(w),key=k(p),t=at(b,+e),end=at(b,+e)+ +d/2;
 let v=(low?(key<48?47:39):key>=60?61:44)+swell[b]+(!low&&key<60&&key>=57?3:0);
 if(!low&&key>=60)v+=Math.round((key-60)*.7);
 if(orn){N.push([key,t,.13,v-8],[key==62?63:57,t+.12,.13,v-12],[key,t+.24,end-t-.1,v-3])}
 else N.push([key,t,end-t+.12,v])})));
// Home: rolled gently, left to ring.
['B1','F2','B2','D3','F3','B3','D4'].forEach((p,i)=>N.push([k(p),52+i*.09,9,i==6?56:i?40:46]));
// A string struck again starts afresh: end the earlier note just before.
N.sort((a,b)=>a[1]-b[1]);
N.forEach((n,i)=>{const next=N.slice(i+1).find(m=>m[0]==n[0]&&m[1]<n[1]+n[2]+.03);if(next)n[2]=Math.max(.06,next[1]-n[1]-.03)});
for(const s of form){const seen=new Set(s.match(/\d(?=[A-G])/g));if([...'1234567'].some(e=>!seen.has(e)))throw 'gap in '+s}
fs.writeFileSync('build/launch_video/notes.json',JSON.stringify(N));console.log(N.length,'notes');
