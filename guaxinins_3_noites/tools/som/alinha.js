// alinha A e B pelos ataques (fluxo de energia), quando a onda em si nao repete igual
const d=require('./dsp.js');// uso: node alinha.js pasta_pcm/M_x.f32 A duracao
const [,,f,A0,L0,W0]=process.argv;const ch=d.load(f);const h=64,sr=44100/h;
const n=ch[0].length/h|0,e=new Float32Array(n);const hp=d.bq(ch[0].map((v,i)=>v+ch[1][i]),[.9,-1.8,.9],[-1.79,.81]);for(let i=0;i<n;i++){let s=0;for(let j=0;j<h;j++)s+=hp[i*h+j]**2;e[i]=Math.log(s+1e-4)}
const o=new Float32Array(n);for(let i=8;i<n;i++)o[i]=Math.max(0,(e[i]+e[i-1]+e[i-2]+e[i-3]-e[i-4]-e[i-5]-e[i-6]-e[i-7])/4);
const a=A0*sr|0,w=(+W0||10)*sr|0;const r=[];for(let k=-(.12*sr|0);k<=.12*sr;k++){const b=a+Math.round(L0*sr)+k;let x=0,p=0,q=0;for(let i=-w;i<w;i++){const u=o[a+i]||0,v=o[b+i]||0;x+=u*v;p+=u*u;q+=v*v}r.push([x/Math.sqrt(p*q),(b-a)/sr])}r.sort((x,y)=>y[0]-x[0]);console.log(f,A0,L0,'->',r.slice(0,3).map(v=>v[0].toFixed(2)+' @'+v[1].toFixed(4)).join('  '),' media',(r.reduce((s,v)=>s+v[0],0)/r.length).toFixed(2))
