const fs=require('fs');
// limitador suave: so mexe acima de 0.7
exports.lim=v=>{const a=Math.abs(v);return a<0.7?v:Math.sign(v)*(0.7+0.27*Math.tanh((a-0.7)/0.27))};
exports.save=(f,ch)=>{const n=ch[0].length,b=Buffer.alloc(44+n*4);b.write('RIFF',0);b.writeUInt32LE(36+n*4,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(2,22);b.writeUInt32LE(44100,24);b.writeUInt32LE(176400,28);b.writeUInt16LE(4,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(n*4,40);for(let i=0;i<n;i++)for(let c=0;c<2;c++)b.writeInt16LE(Math.round(Math.max(-1,Math.min(1,ch[c][i]))*32767),44+i*4+c*2);fs.writeFileSync(f,b)};
