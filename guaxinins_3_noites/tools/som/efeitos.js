// Monta os efeitos do jogo com gravacoes livres (ver CREDITOS.txt).
// uso: node efeitos.js pasta_pcm pasta_saida
const d=require('./dsp.js'),w=require('./wav.js');const [,,P,OUT]=process.argv,SR=44100;
const R='80-CC0-RP__',C='80-CC0-cr__',Q='sfx_break__',W='100-CC0-w__',K='kenney_in__',G='rpg_sound__',Z='swishes__',S='sword_-_s__',X='sword_cla__',V='M_Pippin_the_Hunchback',F='fogo__LEGIT_FIR_Fire_Staff_',A='arco__';
// camada: [arquivo, dB, velocidade, atraso s, opcoes{ss,dur,rev,hp,lp,fi,fo,cai}]; cai = velocidade no fim (som que desce, de coisa caindo)
const bell=(r,db,t)=>[G+'metal-ringing',db,r,t,{hp:200}];
const DO=.298; // rebaixa o sino gravado ate um do
const arp=(m,step,db)=>m.map((s,i)=>bell(DO*Math.pow(2,s/12),db-i*.8,i*step));
const E={
 hit_1:[-9,0,[[Q+'bfh1_hit_07',0,1.15,0],[W+'wood_hit_08',-7,1,0]]],
 hit_2:[-9,0,[[Q+'bfh1_hit_02',0,1.2,0],[W+'wood_hit_03',-9,.9,0.03]]],
 hit_3:[-10,0,[[W+'wood_hit_08',0,.9,0],[Q+'bfh1_hit_08',-4,1,0]]],
 hit_4:[-9,0,[[Q+'bfh1_hit_07',0,1.35,0],[W+'wood_hammer_02',-6,1,0]]],
 hurt_1:[-7,0,[[C+'hurt_03',0,1.1,0],[Q+'bfh1_hit_02',-2,1,0]]],
 hurt_2:[-7,0,[[C+'hurt_05',0,1.25,0],[Q+'bfh1_hit_07',-3,.9,0]]],
 sword_1:[-7,0,[[S+'sword.4',-4,1,0],[Z+'swish-7',0,.5,0.02]]],
 sword_2:[-7,0,[[S+'sword.5',-4,.95,0],[Z+'swish-3',0,.45,0]]],
 sword_3:[-7,0,[[S+'sword.6',-4,.9,0],[Z+'swish-8',0,.5,0]]],
 attack:[-8,0,[[Z+'swish-9',0,.42,0],[G+'cloth',-5,1.1,0.02]]],
 // corda do arco longo + a mesma corda mais grave (o corpo do arco) + flecha passando
 bow_1:[-11,0,[[A+'English_Longbow_Shoot',0,1,0,{ss:1.245,dur:.14,fo:.08}],[A+'English_Longbow_Shoot',-3,0.45,0,{ss:1.245,dur:.14,lp:1100,fo:.08}],[A+'Scythian_Recurve_Heavy_Arrow_Pass',-2,1.1,.025,{ss:1.5,dur:.3,hp:350,fi:.02,fo:.2}]]],
 bow_2:[-11,0,[[A+'English_Longbow_Shoot',0,1.05,0,{ss:0.095,dur:.14,fo:.08}],[A+'English_Longbow_Shoot',-3,0.47,0,{ss:0.095,dur:.14,lp:1100,fo:.08}],[A+'Scythian_Recurve_Arrow_Pass',-2,1.1,.025,{ss:0.98,dur:.3,hp:350,fi:.02,fo:.2}]]],
 bow_3:[-11,0,[[A+'English_Longbow_Shoot',0,0.95,0,{ss:0.775,dur:.14,fo:.08}],[A+'English_Longbow_Shoot',-3,0.43,0,{ss:0.775,dur:.14,lp:1100,fo:.08}],[A+'Scythian_Recurve_Heavy_Arrow_Pass',-2,1.1,.025,{ss:0.76,dur:.3,hp:350,fi:.02,fo:.2}]]],
 bow_4:[-11,0,[[A+'English_Longbow_Shoot',0,1,0,{ss:3.195,dur:.14,fo:.08}],[A+'English_Longbow_Shoot',-3,0.45,0,{ss:3.195,dur:.14,lp:1100,fo:.08}],[A+'Scythian_Recurve_Arrow_Passby',-2,1.1,.025,{ss:0.8,dur:.3,hp:350,fi:.02,fo:.2}]]],
 flechada_1:[-10,0,[[A+'Crossbow_Shoot',-3,.6,0,{ss:1.41,dur:.09,lp:3000,fo:.04}],[Q+'bfh1_hit_08',0,1.1,0],[W+'wood_hit_05',-5,1,0]]],
 flechada_2:[-10,0,[[A+'Crossbow_Shoot',-3,.55,0,{ss:.84,dur:.09,lp:3000,fo:.04}],[W+'wood_hit_08',0,1.3,0],[W+'wood_hit_05',-6,1.2,0]]],
 flechada_3:[-10,0,[[A+'Crossbow_Shoot',-3,.65,0,{ss:1.93,dur:.09,lp:3000,fo:.04}],[Q+'bfh1_hit_08',0,1.3,0],[W+'wood_hit_01',-6,.9,0]]],
 tiro_1:[-11,.12,[[W+'hammer_01',0,.8,0],[Q+'bfh1_hit_07',1,1,0],[W+'wood_breaking_01',-6,1.2,0]]],
 tiro_2:[-11,.12,[[W+'hammer_01',0,.72,0],[Q+'bfh1_hit_07',1,.9,0],[W+'wood_breaking_02',-6,1.1,0]]],
 boom:[-8,.1,[[Q+'bfh1_hit_07',0,.55,0,{lp:900}],[Q+'bfh1_hit_02',-2,.6,0],[R+'stones_03',-14,.8,.05]]],
 explode:[-7,.2,[[Q+'bfh1_hit_07',0,.42,0,{lp:1200}],[R+'spell_fire_06',-5,.6,0],[W+'metal_slam_01',-6,.5,0,{lp:1500}],[R+'stones_02',-15,.8,.12]]],
 fire_1:[-8,0,[[F+'8_Audio',0,1.05,0,{dur:.6,fo:.25}],[Z+'swish-7',-8,.3,0]]],
 fire_2:[-8,0,[[F+'11_Audio',0,1,0,{dur:.6,fo:.25}],[F+'7_Audio',-3,.9,0]]],
 fire_3:[-8,0,[[F+'8_Audio',0,.9,0,{dur:.65,fo:.25}],[F+'6_Audio',-6,1.2,0]]],
 fireball:[-6,0,[[F+'3_Audio',0,1,0,{fo:.4}],[F+'19_Audio',-1,.95,.05,{fi:.1,fo:.6}],[F+'24_Audio',-9,1,.05,{ss:9.6,dur:1.3,fi:.15,fo:.5,hp:700}]]],
 estouro:[-6,.15,[['julien__fireball',0,1,0,{ss:.36,dur:1.2,fo:.5}],[Q+'bfh1_hit_07',-1,.5,0,{lp:1400}],[F+'9_Audio',-2,.8,0],[R+'stones_03',-16,.9,.1]]],
 meteoro:[-6,0,[[F+'5_Audio',0,1.7,0,{ss:4.7,dur:1.04,cai:.8,fi:.5,fo:.08}],[F+'25_Audio',-4,1.1,0,{ss:6.9,dur:.66,cai:.5,fi:.45,fo:.08}],[F+'24_Audio',-9,1.5,0,{ss:9.7,dur:.95,cai:.8,fi:.5,fo:.08,hp:600}]]],
 impacto:[-4.5,.3,[[Q+'bfh1_hit_07',2,.3,0,{lp:900}],[W+'metal_slam_01',-3,.35,0,{lp:700}],['julien__fireball',-2,.75,0,{ss:.4,dur:1.2,fo:.5}],[W+'wood_breaking_01',-8,.5,0,{lp:3500}],[F+'17_Audio',-7,.75,.1,{fo:.8}],[R+'stones_02',-9,.7,.22],[Q+'bfh1_rock_breaking_02',-12,.7,.3],[Q+'bfh1_rock_falling_03',-15,.8,.7]]],
 ice:[-8,.1,[[Q+'bfh1_glass_breaking_01',0,1,0],[Q+'bfh1_glass_breaking_06',-5,1.15,.02,{dur:.5,fo:.2}]]],
 charge:[-8,.15,[[R+'spell_fire_05',0,.62,0,{rev:1,fi:.3}],[G+'metal-ringing',-10,DO,.3,{rev:1}]]],
 clank:[-8,.12,[[G+'metal-ringing',-2,.55,0],[W+'metal_sheet_05',0,.8,0]]],
 shield:[-8,.25,[[W+'metal_sheet_06',0,.75,0],bell(DO*1.498,-4,.02),[X+'sword_clash.10',-12,.7,0]]],
 taunt:[-7,.12,[[C+'troll_02',0,1.15,.05],[C+'grunt_04',-5,.95,.32],[W+'metal_sheet_05',-6,.8,0]]],
 boss_roar_1:[-6,.3,[[C+'monster_07',0,.6,0],[R+'creature_roar_03',-1,.62,.08],[C+'roar_02',-3,.55,.1]]],
 boss_roar_2:[-6,.3,[[C+'monster_06',0,.5,0],[R+'creature_roar_01',-1,.5,.15],[C+'troll_01',-3,.55,.1]]],
 light_1:[-9,.15,[[R+'spell_02',0,1,0],bell(DO*2,-9,0)]],
 light_2:[-9,.15,[[R+'spell_01',0,1.15,0],bell(DO*2.245,-9,.04)]],
 light_3:[-9,.15,[[R+'spell_02',0,1.12,0],bell(DO*2.52,-9,0)]],
 heal:[-9,.35,[...arp([7,12,16,19],.1,0),[R+'item_gem_04',-14,1,.1]]],
 holy:[-7,.4,[bell(DO/2,0,0),bell(DO,-3,.02),bell(DO*1.26,-6,.22),bell(DO*1.498,-7,.4),[G+'spell',-6,.8,0,{fi:.2}]]],
 ley:[-8,.4,[[G+'spell',0,.62,0,{fi:.25,lp:1800}],bell(DO/2,-4,.1),bell(DO*.75,-7,.5)]],
 craft:[-9,.18,[[G+'chainmail2',-5,1.1,0],bell(DO*1.498,-3,.09),bell(DO*2,-3,.2)]],
 pickup_1:[-9,0,[[R+'item_coins_01',0,1,0],[G+'coin3',-8,1,0]]],
 pickup_2:[-9,0,[[R+'item_coins_03',0,1.08,0,{dur:.35,fo:.12}],[G+'coin3',-8,1.1,0]]],
 pickup_3:[-9,0,[[R+'item_coins_02',0,1.12,0,{dur:.38,fo:.12}],[G+'coin3',-9,.95,0]]],
 deny:[-10,0,[[W+'wood_hammer_02',0,.7,0],[W+'wood_hammer_02',-1,.6,.12]]],
 click:[-10,0,[[K+'drop_003',0,.95,0],[W+'wood_hit_05',-3,1.5,0]]],
 chord_1:[-7,.1,[[V,0,1,0,{ss:.03,dur:.78,fo:.45}],[S+'sword.4',-12,1,0]]],
 chord_2:[-7,.1,[[V,0,1,0,{ss:5.59,dur:.78,fo:.45}],[S+'sword.6',-12,1,0]]],
 hymn:[-8,.12,[[V,0,1,0,{ss:.02,dur:3.15,fo:.8}]]],
 march:[-7,.08,[...[0,.2,.4,.6,.8].map((t,i)=>[i%2?W+'wood_hammer_01':Q+'bfh1_hit_02',i%2?-8:-2,i%2?1.3:.85,t]),[V,0,1,0,{ss:5.2,dur:1.6,fo:.5}]]],
 vitoria:[-8,0,[['M_Heroic_Reception',0,1,0,{ss:20.86,dur:4.4,fo:.4}]]],
 derrota:[-8,0,[['M_Der_Kleber_Sting',0,1,0,{ss:.95,dur:6,fo:1}]]],
};
const cache={};const src=(f,o)=>{const k=f+(o.ss||0)+'/'+(o.dur||0);if(cache[k])return cache[k];let ch=d.load(P+'/'+f+'.f32');if(o.ss!==undefined)ch=ch.map(c=>c.slice(o.ss*SR|0,((o.ss+o.dur)*SR)|0));else ch=d.trim(ch)[0];const g=Math.pow(10,(-12-d.loud(ch))/20);return cache[k]=ch.map(c=>c.map(v=>v*g))};
const pole=(x,fc,hp)=>{const a=1-Math.exp(-2*Math.PI*fc/SR);let y=0,z=0;return x.map(v=>{y+=a*(v-y);z+=a*(y-z);return hp?v-z:z})};
const layer=([f,db,r=1,at=0,o={}])=>{let ch=src(f,o).map(c=>Float32Array.from(c));if(o.rev)ch=ch.map(c=>c.reverse());
 const n0=ch[0].length,r1=o.cai||r,n=Math.floor((n0-2)/((r+r1)/2));
 if(r>1)ch=ch.map(c=>pole(c,19000/r)); // evita chiado ao acelerar
 ch=ch.map(c=>{const y=new Float32Array(n);for(let i=0;i<n;i++){const p=i*r+(r1-r)*i*i/(2*n),k=p|0,t=p-k,a=c[Math.max(0,k-1)],b=c[k],e=c[Math.min(n0-1,k+1)],g=c[Math.min(n0-1,k+2)];y[i]=b+.5*t*(e-a+t*(2*a-5*b+4*e-g+t*(3*(b-e)+g-a)))}return y});
 if(o.dur&&o.ss===undefined)ch=ch.map(c=>c.slice(0,o.dur*SR|0));
 if(o.hp)ch=ch.map(c=>pole(c,o.hp,1));if(o.lp)ch=ch.map(c=>pole(c,o.lp));
 const m=ch[0].length,fi=(o.fi||.0008)*SR,fo=(o.fo||.012)*SR,g=Math.pow(10,db/20);
 for(const c of ch)for(let i=0;i<m;i++)c[i]*=g*Math.min(1,i/fi)*Math.min(1,(m-i)/fo);return{ch,at:at*SR|0}};
// reverberacao de sala (Schroeder/Freeverb)
const verb=(x,sp)=>{const y=new Float32Array(x.length);for(const D of [1116,1188,1277,1356,1422,1491]){const b=new Float32Array(D+sp);let p=0,l=0;for(let i=0;i<x.length;i++){const v=b[p];y[i]+=v/6;l=v*.7+l*.3;b[p]=x[i]+l*.8;p=(p+1)%b.length}}for(const D of [556,441,225]){const b=new Float32Array(D+sp);let p=0;for(let i=0;i<y.length;i++){const v=b[p],q=y[i];y[i]=v-q;b[p]=q+v*.5;p=(p+1)%b.length}}return y};
for(const[n,[L,wet,ls]]of Object.entries(E)){
 const Ls=ls.map(layer);const len=Math.max(...Ls.map(l=>l.at+l.ch[0].length))+(wet?wet*3*SR|0:0);let o=[new Float32Array(len),new Float32Array(len)];
 for(const l of Ls)for(let c=0;c<2;c++)for(let i=0;i<l.ch[c].length;i++)o[c][l.at+i]+=l.ch[c][i];
 if(wet)o=o.map((c,k)=>{const v=verb(c,k*23);return c.map((s,i)=>s+v[i]*wet*2.2)});
 o=o.map(c=>pole(c,30,1));const f=Math.min(len/4,(wet?wet*2:.01)*SR)|0;for(const c of o)for(let i=0;i<f;i++)c[len-1-i]*=i/f;
 let g=Math.pow(10,(L-d.loud(o))/20),pk=0;for(const c of o)for(const v of c)pk=Math.max(pk,Math.abs(v));const g1=Math.min(g,1.7/pk);
 o=o.map(c=>c.map(v=>w.lim(v*g1)));o=d.trim(o)[0];let q=0;for(const c of o)for(const v of c)q=Math.max(q,Math.abs(v));
 w.save(OUT+'/'+n+'.wav',o);console.log(n.padEnd(12),(o[0].length/SR).toFixed(2)+'s','alvo',L,'ficou',d.loud(o).toFixed(1),'pico',q.toFixed(2),g1<g?'(freado '+(20*Math.log10(g/g1)).toFixed(1)+' dB)':'')}
