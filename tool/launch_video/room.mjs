// Puts the piano in a soft hall and rounds off the top.
import fs from 'fs';
const b=fs.readFileSync('build/launch_video/piano.f32'),x=new Float32Array(b.buffer.slice(b.byteOffset,b.byteOffset+b.length)),N=x.length/2,SR=44100;
const ch=[0,1].map(c=>Float32Array.from({length:N},(_,i)=>x[i*2+c]));
function verb(s,off){const o=new Float32Array(N),pre=1100;for(const[d,g]of[[1687,.86],[1801,.85],[1931,.845],[2053,.84],[2251,.83],[2389,.82]]){const D=d+off,q=new Float32Array(D);let p=0,lp=0;for(let i=0;i<N;i++){const y=q[p];lp+=.3*(y-lp);q[p]=(i>=pre?s[i-pre]:0)+lp*g*1.05;o[i]+=y/6;p=(p+1)%D}}
 for(const d of[225,556,441,341]){const D=d+off,q=new Float32Array(D);let p=0;for(let i=0;i<N;i++){const y=q[p],v=o[i]+y*.6;q[p]=v;o[i]=y-v*.6;p=(p+1)%D}}return o}
const mono=Float32Array.from(ch[0],(v,i)=>(v+ch[1][i])/2),rv=[verb(mono,0),verb(mono,29)],out=Buffer.alloc(N*8);
for(let i=0;i<N;i++){const f=Math.min(1,(N-i)/(1.1*SR));for(const c of[0,1])out.writeFloatLE((ch[c][i]*.8+mono[i]*.2+rv[c][i]*.4)*f*f,(i*2+c)*4)}
fs.writeFileSync('build/launch_video/audio.f32',out);
