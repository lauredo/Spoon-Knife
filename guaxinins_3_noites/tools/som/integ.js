const d=require('./dsp.js');
// loudness integrado simples com porta
exports.integ=ch=>{const k=ch.map(d.K);const w=17640,b=[];for(let i=0;i+w<=k[0].length;i+=w/2){let s=0;for(let j=i;j<i+w;j++)s+=k[0][j]**2+k[1][j]**2;b.push(s/w)}const l=x=>-0.691+10*Math.log10(x+1e-12);const m=a=>a.reduce((p,c)=>p+c,0)/a.length;let g=b.filter(x=>l(x)>-60);const r=l(m(g))-10;g=g.filter(x=>l(x)>r);return l(m(g))};
