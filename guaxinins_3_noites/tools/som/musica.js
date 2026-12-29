// Corta uma musica em laco e nivela o volume.
// uso: node musica.js pasta_pcm pasta_saida Leblon dia_luta A B LUFS [inteira]
// A e B em segundos, a mesma batida em dois lugares (vem de loop.js, com o ajuste fino de alinha.js).
// "inteira": a musica acaba em B; o rabo dela toca por cima do recomeco em A.
const d=require('./dsp.js'),{integ}=require('./integ.js'),w=require('./wav.js');
const [,,P,OUT,src,dst,A0,B0,tgt,full]=process.argv,SR=44100;let A=Math.round(A0*SR),B=Math.round(B0*SR);
let ch=d.load(P+'/M_'+src+'.f32');const T=full?4*SR:0;
if(full){ch=ch.map(c=>{const o=new Float32Array(B+T);o.set(c.subarray(0,B));for(let i=0;i<T;i++)o[B+i]=c[A+i]+(c[B+i]||0)*Math.min(1,(T-i)/SR);return o});A+=T;B+=T}
let s0=0;while(Math.abs(ch[0][s0])<0.003&&Math.abs(ch[1][s0])<0.003)s0++;s0=Math.max(0,s0-200);
const g=Math.pow(10,(+tgt-integ(ch.map(c=>c.slice(s0,B))))/20),X=full?0:3528;let over=0;
const out=ch.map(c=>{const o=new Float32Array(B-s0);for(let i=s0;i<B;i++){let v=c[i];if(i>=B-X){const k=(i-(B-X))/X;v=v*Math.cos(k*Math.PI/2)**2+c[A-(B-i)]*Math.sin(k*Math.PI/2)**2}v*=g;if(Math.abs(v)>0.7)over++;o[i-s0]=w.lim(v)}return o});
// sobra depois do laco: o motor espia a amostra seguinte, e o fim do arquivo viraria um estalo
w.save(OUT+'/'+dst+'.wav',out.map(o=>{const q=new Float32Array(o.length+4410);q.set(o);q.set(o.subarray(A-s0,A-s0+4410),o.length);return q}));console.log(`"${dst}": [${A-s0}, ${B-s0}],`,((B-s0)/SR).toFixed(1)+'s ganho',(20*Math.log10(g)).toFixed(1),'limitado',(100*over/out[0].length/2).toFixed(2)+'%','LUFS',integ(out).toFixed(1));
