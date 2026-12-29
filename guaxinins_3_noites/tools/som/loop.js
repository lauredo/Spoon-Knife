// acha A,B tais que o trecho em volta de A soe igual ao trecho em volta de B
const d=require('./dsp.js'),fs=require('fs');const [,,f,minL,maxL,maxA]=process.argv;const ch=d.load(f);const n=ch[0].length,H=2048,N=4096;
const m=new Float32Array(n);for(let i=0;i<n;i++)m[i]=(ch[0][i]+ch[1][i])/2;
const T=Math.floor((n-N)/H),B=48,F=[];const ed=[];for(let b=0;b<=B;b++)ed.push(Math.round(4*Math.pow(1500/4,b/B)));
for(let t=0;t<T;t++){const re=new Float64Array(N),im=new Float64Array(N);for(let i=0;i<N;i++)re[i]=m[t*H+i]*(0.5-0.5*Math.cos(2*Math.PI*i/N));d.fft(re,im);const v=new Float32Array(B);for(let b=0;b<B;b++){let s=0;for(let k=ed[b];k<Math.max(ed[b]+1,ed[b+1]);k++)s+=re[k]**2+im[k]**2;v[b]=Math.log(s+1e-3)}F.push(v)}
const avg=new Float32Array(B);for(const v of F)for(let b=0;b<B;b++)avg[b]+=v[b]/T;for(const v of F)for(let b=0;b<B;b++)v[b]-=avg[b];
const fps=44100/H,W=Math.round(3*fps);const res=[];
// por diagonal (defasagem L): soma corrida das distancias
for(let L=Math.round(minL*fps);L<=Math.min(maxL*fps,T-2*W);L++){let D=new Float32Array(T-L);for(let t=0;t<T-L;t++){let s=0,q=0;const a=F[t],c=F[t+L];for(let b=0;b<B;b++){s+=(a[b]-c[b])**2;q+=a[b]**2+c[b]**2}D[t]=s/(q+1e-6)}let s=0;let best=9,bt=0;for(let t=0;t<T-L;t++){s+=D[t];if(t>=2*W){s-=D[t-2*W];const c=t-W;if(c<=maxA*fps&&s/(2*W)<best){best=s/(2*W);bt=c}}}if(best<9)res.push([best,bt,L])}
res.sort((a,b)=>a[0]-b[0]);const pick=[];for(const r of res){if(pick.every(p=>Math.abs(p[2]-r[2])>6))pick.push(r);if(pick.length>=6)break}
for(const [s,t,L] of pick){const A=t*H;let bo=0,bc=-9;const w=44100*1;for(let o=-2600;o<=2600;o+=(1)){let x=0;for(let i=-w/2;i<w/2;i+=16)x+=m[A+i]*m[A+L*H+o+i];if(x>bc){bc=x;bo=o}}const E=A+L*H+bo;let x=0,p=0,q=0;for(let i=-w/2;i<w/2;i++){x+=m[A+i]*m[E+i];p+=m[A+i]**2;q+=m[E+i]**2}
 console.log(f.split('M_')[1].slice(0,9),'dif',s.toFixed(3),'A',(A/44100).toFixed(2),'B',(E/44100).toFixed(2),'dur',((E-A)/44100).toFixed(2),'corr',(x/Math.sqrt(p*q)).toFixed(3),'amostras',A,E)}
