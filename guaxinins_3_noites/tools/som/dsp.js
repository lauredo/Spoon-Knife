const fs=require('fs');
exports.load=f=>{const b=fs.readFileSync(f);const a=new Float32Array(b.buffer,b.byteOffset,b.length>>2);const n=a.length>>1;const L=new Float32Array(n),R=new Float32Array(n);for(let i=0;i<n;i++){L[i]=a[2*i];R[i]=a[2*i+1]}return[L,R]};
exports.trim=(ch,th=0.004)=>{let pk=0;for(const c of ch)for(const v of c)pk=Math.max(pk,Math.abs(v));const t=pk*th*2.5;let a=0,b=ch[0].length-1;while(a<b&&Math.max(Math.abs(ch[0][a]),Math.abs(ch[1][a]))<t)a++;while(b>a&&Math.max(Math.abs(ch[0][b]),Math.abs(ch[1][b]))<t)b--;return[ch.map(c=>c.slice(a,b+1)),pk]};
// ponderacao K (BS.1770, 44.1k)
const bq=(x,b,a)=>{const y=new Float32Array(x.length);let x1=0,x2=0,y1=0,y2=0;for(let i=0;i<x.length;i++){const v=b[0]*x[i]+b[1]*x1+b[2]*x2-a[0]*y1-a[1]*y2;x2=x1;x1=x[i];y2=y1;y1=v;y[i]=v}return y};
exports.bq=bq;
exports.K=x=>bq(bq(x,[1.5308412,-2.6509799,1.1690790],[-1.6636551,0.7125954]),[1,-2,1],[-1.9891697,0.9891991]);
// volume percebido maximo em janela de 0.1 s (efeito curto) ou integrado (musica)
exports.loud=(ch,win=0.1)=>{const k=ch.map(exports.K);const w=Math.round(win*44100),n=k[0].length;let best=0,s=0;for(let i=0;i<n;i++){s+=k[0][i]**2+k[1][i]**2;if(i>=w)s-=k[0][i-w]**2+k[1][i-w]**2;if(s>best)best=s}return -0.691+10*Math.log10(best/w+1e-12)};
exports.fft=(re,im)=>{const n=re.length;for(let i=1,j=0;i<n;i++){let b=n>>1;for(;j&b;b>>=1)j^=b;j^=b;if(i<j){[re[i],re[j]]=[re[j],re[i]];[im[i],im[j]]=[im[j],im[i]]}}for(let l=2;l<=n;l<<=1){const a=-2*Math.PI/l;for(let i=0;i<n;i+=l)for(let k=0;k<l/2;k++){const c=Math.cos(a*k),s=Math.sin(a*k),p=i+k,q=p+l/2;const xr=re[q]*c-im[q]*s,xi=re[q]*s+im[q]*c;re[q]=re[p]-xr;im[q]=im[p]-xi;re[p]+=xr;im[p]+=xi}}};
exports.spec=(ch,N=4096)=>{const n=ch[0].length,m=new Float64Array(N/2);for(let o=0;o==0||o+N/2<n;o+=N/2){const re=new Float64Array(N),im=new Float64Array(N);for(let i=0;i<N;i++)if(o+i<n)re[i]=(ch[0][o+i]+ch[1][o+i])*0.5*(0.5-0.5*Math.cos(2*Math.PI*i/N));exports.fft(re,im);for(let i=0;i<N/2;i++)m[i]+=re[i]**2+im[i]**2}return m};
