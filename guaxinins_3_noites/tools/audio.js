// Trilha e efeitos dos Guaxinins, tocados por instrumentos sintetizados (cordas por Karplus-Strong,
// sopros aditivos, percussão modal). A música está escrita em notas aqui embaixo: dá para reescrever.
// Uso: node tools/audio.js <pasta_wav> [nomes...]   depois: godot --headless -s res://tools/import_audio.gd -- <pasta_wav>
'use strict';
const fs = require('fs'), path = require('path');
const SR = 44100, OUT = process.argv[2], ONLY = process.argv.slice(3);
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647, rr = (a, b) => a + (b - a) * rnd();
const N = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const midi = s => { const m = /^([A-G])(#|b)?(\d)$/.exec(s); return N[m[1]] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0) + (+m[3] + 1) * 12; };
const hz = m => 440 * 2 ** ((m - 69) / 12);

// ── mesa de som ─────────────────────────────────────────────────────────────
class Mix {
  constructor(sec, loop) { this.n = Math.round(sec * SR); this.loop = loop; const t = loop ? this.n : this.n; this.L = new Float32Array(t); this.R = new Float32Array(t); this.SL = new Float32Array(t); this.SR = new Float32Array(t); }
  add(buf, at, gain = 1, pan = 0, send = 0.2) {
    let i0 = Math.round(at * SR); const gl = gain * Math.cos((pan + 1) * Math.PI / 4), gr = gain * Math.sin((pan + 1) * Math.PI / 4);
    for (let i = 0; i < buf.length; i++) { let j = i0 + i; if (j < 0) { if (!this.loop) continue; j += this.n; } if (j >= this.n) { if (!this.loop) break; j %= this.n; }
      this.L[j] += buf[i] * gl; this.R[j] += buf[i] * gr; this.SL[j] += buf[i] * gl * send; this.SR[j] += buf[i] * gr * send; }
  }
  // Reverb de sala (Schroeder/Freeverb). Em loop, roda duas voltas para a cauda emendar.
  verb(size = 0.82, damp = 0.35, wet = 1) {
    const run = (inp, spread) => { const cs = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617].map(d => ({ b: new Float32Array(d + spread), i: 0, s: 0 })), as = [556, 441, 341, 225].map(d => ({ b: new Float32Array(d + spread), i: 0 }));
      const out = new Float32Array(this.n), pre = 900; for (let pass = this.loop ? 0 : 1; pass < 2; pass++) for (let i = 0; i < this.n; i++) {
        const x = (i >= pre ? inp[i - pre] : this.loop ? inp[this.n + i - pre] : 0) * 0.03; let y = 0;
        for (const c of cs) { const o = c.b[c.i]; c.s = o * (1 - damp) + c.s * damp; c.b[c.i] = x + c.s * size; if (++c.i >= c.b.length) c.i = 0; y += o; }
        for (const a of as) { const o = a.b[a.i]; const v = y + o * 0.5; a.b[a.i] = v; if (++a.i >= a.b.length) a.i = 0; y = o - v * 0.5; }
        out[i] = y; } return out; };
    const a = run(this.SL, 0), b = run(this.SR, 23); for (let i = 0; i < this.n; i++) { this.L[i] += a[i] * wet; this.R[i] += b[i] * wet; } return this;
  }
  save(name, peak = 0.86) {
    let hpL = 0, hpR = 0, pL = 0, pR = 0; for (let i = 0; i < this.n; i++) { hpL = 0.9965 * (hpL + this.L[i] - pL); pL = this.L[i]; hpR = 0.9965 * (hpR + this.R[i] - pR); pR = this.R[i]; this.L[i] = hpL; this.R[i] = hpR; }
    let e = 0; for (let i = 0; i < this.n; i++) e += this.L[i] ** 2 + this.R[i] ** 2; const rms = Math.sqrt(e / this.n / 2); let m = 0; for (let i = 0; i < this.n; i++) m = Math.max(m, Math.abs(this.L[i]), Math.abs(this.R[i]));
    const g = this.loop ? Math.min(0.125 / rms, 2.2 / m) : 1 / m; m = 0; for (const b of [this.L, this.R]) for (let i = 0; i < this.n; i++) { b[i] = Math.tanh(b[i] * g * (this.loop ? 1 : 1.1)); m = Math.max(m, Math.abs(b[i])); }
    const w = Buffer.alloc(44 + this.n * 4); w.write('RIFF', 0); w.writeUInt32LE(36 + this.n * 4, 4); w.write('WAVEfmt ', 8); w.writeUInt32LE(16, 16); w.writeUInt16LE(1, 20); w.writeUInt16LE(2, 22); w.writeUInt32LE(SR, 24); w.writeUInt32LE(SR * 4, 28); w.writeUInt16LE(4, 32); w.writeUInt16LE(16, 34); w.write('data', 36); w.writeUInt32LE(this.n * 4, 40);
    const fade = this.loop ? 0 : Math.min(900, this.n >> 2); for (let i = 0; i < this.n; i++) { const f = fade && i > this.n - fade ? (this.n - i) / fade : 1; w.writeInt16LE(Math.round(this.L[i] / m * peak * f * 32767), 44 + i * 4); w.writeInt16LE(Math.round(this.R[i] / m * peak * f * 32767), 46 + i * 4); }
    fs.writeFileSync(path.join(OUT, name + '.wav'), w); const seam = this.loop ? Math.abs(this.L[0] - this.L[this.n - 1]) / m : 0; console.log(name.padEnd(12), (this.n / SR).toFixed(1) + 's', 'rms', (rms * g).toFixed(3), this.loop ? 'emenda ' + seam.toFixed(4) : '');
  }
}
const buf = sec => new Float32Array(Math.max(1, Math.round(sec * SR)));
const map = (sec, f) => { const b = buf(sec); for (let i = 0; i < b.length; i++) b[i] = f(i / SR, i); return b; };
// filtro de estado variável; tipo: 'lp' | 'bp' | 'hp'; fc pode ser função do tempo
const filt = (b, type, fc, q = 0.8) => { let lo = 0, bd = 0; const o = new Float32Array(b.length); for (let i = 0; i < b.length; i++) { const f = 2 * Math.sin(Math.PI * Math.min(typeof fc === 'function' ? fc(i / SR) : fc, SR * 0.16) / SR); for (let k = 0; k < 2; k++) { const hi = b[i] - lo - bd / q; bd += f * hi * 0.5; lo += f * bd * 0.5; o[i] = type === 'lp' ? lo : type === 'bp' ? bd / q : hi; } } return o; };
const sum = (...bs) => { const o = new Float32Array(Math.max(...bs.map(b => b.length))); for (const b of bs) for (let i = 0; i < b.length; i++) o[i] += b[i]; return o; };
const gain = (b, g) => b.map(x => x * g);
const noise = sec => map(sec, () => rnd() * 2 - 1);

// ── instrumentos ────────────────────────────────────────────────────────────
// Corda dedilhada: palheta em posição variável, perda por afinação, caixa do violão ressoando
function pluck(m, dur, vel = 0.8, o = {}) {
  const f = hz(m) * 2 ** (rr(-3, 3) / 1200), P = SR / f, st = o.damp ?? 0.42, n = Math.floor(P - st - 0.1), fr = P - st - n, len = Math.round((dur + 0.25) * SR), out = new Float32Array(len), d = new Float32Array(n);   // o filtro também atrasa: entra na conta da afinação
  const bright = o.bright ?? 0.55; let lp = 0; for (let i = 0; i < n; i++) { lp += (rnd() * 2 - 1 - lp) * (0.15 + bright * vel); d[i] = lp; }
  const pp = Math.max(1, Math.round(n * (o.pos ?? rr(0.16, 0.24)))), ex = d.slice(); for (let i = 0; i < n; i++) d[i] = ex[i] - 0.85 * ex[(i + n - pp) % n];
  const T = (o.sus ?? 2.6) * (110 / f) ** 0.35, loss = Math.pow(0.001, 1 / (f * T)); let i = 0, prev = 0, ap = 0, apx = 0; const c = (1 - fr) / (1 + fr);
  for (let k = 0; k < len; k++) { const x = d[i], av = (1 - st) * x + st * prev; prev = x; const y = c * (av - ap) + apx; apx = av; ap = y; d[i] = y * loss; if (++i >= n) i = 0; const t = k / SR; out[k] = x * (t > dur ? Math.exp(-(t - dur) * (o.mute ?? 26)) : 1); }
  if (o.dry) return gain(out, vel); const b1 = filt(out, 'bp', 105, 3), b2 = filt(out, 'bp', 215, 3), b3 = filt(out, 'bp', 430, 2); for (let k = 0; k < len; k++) out[k] = (out[k] + b1[k] * 0.35 + b2[k] * 0.28 + b3[k] * 0.12) * vel * 1.1; return out;
}
const bass = (m, dur, vel = 0.9) => { const p = pluck(m, dur, vel, { bright: 0.22, damp: 0.5, sus: 1.6, dry: true, mute: 18 }), f = hz(m); const s = map(dur + 0.2, t => Math.sin(2 * Math.PI * f * t) * Math.exp(-t * 2.2) * Math.min(1, t * 160) * (t > dur ? Math.exp(-(t - dur) * 20) : 1) * 0.55 * vel); return sum(filt(p, 'lp', 900), s); };
// Sopro aditivo: vibrato que chega atrasado, ataque com ar, harmônicos que abrem com a força
function wind(m, dur, vel, harm, o = {}) { const f = hz(m), ph = rnd() * 6, a = o.att ?? 0.045, rel = o.rel ?? 0.09, vr = rr(4.9, 5.6), air = filt(noise(dur + rel), 'bp', Math.min(f * 2, 5000), 1.2); let p = 0; const slide = o.slide ? 2 ** (-o.slide / 12) : 1;
  return map(dur + rel, (t, i) => { const vib = 1 + 0.0055 * Math.min(1, Math.max(0, (t - 0.16) * 3)) * Math.sin(2 * Math.PI * vr * t + ph), bend = 1 + (slide - 1) * Math.exp(-t * 28); p += 2 * Math.PI * f * vib * bend / SR; const e = Math.min(1, t / a) * (t > dur ? Math.max(0, 1 - (t - dur) / rel) : 1) * (0.86 + 0.14 * Math.exp(-t * 3)), op = Math.min(1, t * 9); let y = 0; for (let k = 0; k < harm.length; k++) y += harm[k] * Math.sin(p * (k + 1)) * (k ? 0.55 + 0.45 * op : 1); return (y + air[i] * (o.air ?? 0.10) * (0.5 + Math.exp(-t * 22) * 2)) * e * vel; }); }
const flute = (m, d, v = 0.6) => wind(m, d, v, [1, 0.32, 0.12, 0.05, 0.02], { air: 0.13 });
const clar = (m, d, v = 0.6) => wind(m, d, v * 0.8, [1, 0.05, 0.42, 0.04, 0.24, 0.03, 0.12, 0.02, 0.06], { air: 0.05, att: 0.03, slide: 0.6 });
const reed = (m, d, v = 0.6) => sum(...[-7, 0, 8].map(c => { const f = hz(m) * 2 ** (c / 1200); let p = rnd() * 6; return map(d + 0.05, t => { p += 2 * Math.PI * f / SR; let y = 0; for (let k = 1; k < 13; k++) y += Math.sin(p * k) / k ** 1.05 * (k % 2 ? 1 : 0.6); return y * Math.min(1, t / 0.018) * (t > d ? Math.max(0, 1 - (t - d) / 0.05) : 1) * v * 0.26 * (0.9 + 0.1 * Math.sin(t * 34)); }); }));
const brass = (m, d, v = 0.7) => { const f = hz(m); const raw = sum(...[-5, 4].map(c => { let p = rnd(); const ff = f * 2 ** (c / 1200); return map(d + 0.1, t => { p += ff * (1 - 0.02 * Math.exp(-t * 40)) / SR; return (p % 1) * 2 - 1; }); })); const y = filt(raw, 'lp', t => f * (1.4 + 5.5 * v * Math.min(1, t / 0.05) * (0.55 + 0.45 * Math.exp(-t * 5))), 0.9); return y.map((x, i) => { const t = i / SR; return x * 0.45 * v * Math.min(1, t / 0.025) * (t > d ? Math.max(0, 1 - (t - d) / 0.1) : 1); }); };
const strings = (m, d, v = 0.5, att = 0.25) => { const f = hz(m); const raw = sum(...[-9, -3, 4, 10].map(c => { let p = rnd(); const ff = f * 2 ** (c / 1200), vr = rr(4.5, 6); return map(d + 0.35, t => { p += ff * (1 + 0.003 * Math.sin(t * vr * 6.28)) / SR; return (p % 1) * 2 - 1; }); })); return filt(raw, 'lp', Math.min(3800, f * 5), 0.7).map((x, i) => { const t = i / SR; return x * 0.16 * v * Math.min(1, t / att) * (t > d ? Math.max(0, 1 - (t - d) / 0.35) : 1); }); };
const modal = (f, dur, v, parts) => map(dur, t => { let y = 0; for (const [r, a, dc] of parts) y += a * Math.sin(2 * Math.PI * f * r * t) * Math.exp(-t * dc); return y * v * Math.min(1, t * 700); });
const vibes = (m, d, v = 0.5) => { const b = modal(hz(m), d + 1.2, v, [[1, 1, 2.0], [4, 0.28, 5], [10.1, 0.08, 14]]); return b.map((x, i) => x * (1 + 0.16 * Math.sin(i / SR * 34)) * (i / SR > d ? Math.exp(-(i / SR - d) * 5) : 1)); };
const marimba = (m, v = 0.6) => modal(hz(m), 0.6, v, [[1, 1, 9], [3.93, 0.35, 22], [9.2, 0.12, 45]]);
const bell = (m, v = 0.5, d = 1.6) => modal(hz(m), d, v, [[1, 1, 2.6], [2.01, 0.5, 3.8], [2.76, 0.35, 5], [5.4, 0.22, 8], [8.9, 0.1, 14]]);
// percussão
const kick = (v = 1, f0 = 105, f1 = 46, dc = 9) => { let p = 0; return sum(map(0.5, t => { p += 2 * Math.PI * (f1 + (f0 - f1) * Math.exp(-t * 34)) / SR; return Math.sin(p) * Math.exp(-t * dc) * v; }), gain(filt(map(0.02, t => (rnd() * 2 - 1) * Math.exp(-t * 260)), 'lp', 2500), 0.5 * v)); };
const shaker = (v = 0.3, d = 0.055) => filt(map(d + 0.05, t => (rnd() * 2 - 1) * Math.min(1, t / 0.012) * Math.exp(-Math.max(0, t - 0.012) / d * 3) * v), 'hp', 5200, 0.8);
const rim = (v = 0.4) => modal(1650, 0.09, v, [[1, 1, 60], [1.52, 0.6, 75], [2.6, 0.3, 95]]);
const brush = (v = 0.3) => filt(map(0.22, t => (rnd() * 2 - 1) * Math.exp(-t * 20) * v), 'bp', 3100, 0.7);
const snare = (v = 0.5) => sum(filt(map(0.2, t => (rnd() * 2 - 1) * Math.exp(-t * 24) * v), 'hp', 1500, 0.8), modal(190, 0.16, v * 0.7, [[1, 1, 26], [1.6, 0.5, 34]]));
const tom = (m, v = 0.7) => { let p = 0; const f = hz(m); return sum(map(0.55, t => { p += 2 * Math.PI * f * (1 + 0.6 * Math.exp(-t * 30)) / SR; return Math.sin(p) * Math.exp(-t * 8) * v; }), gain(filt(map(0.03, t => (rnd() * 2 - 1) * Math.exp(-t * 130)), 'lp', 1800), v * 0.6)); };
const tri = (open, v = 0.16) => modal(4100, open ? 0.55 : 0.08, v, [[1, 1, open ? 7 : 55], [1.62, 0.7, open ? 9 : 60], [2.4, 0.5, open ? 12 : 70]]);
const agogo = (hi, v = 0.25) => modal(hi ? 1130 : 760, 0.25, v, [[1, 1, 18], [2.72, 0.5, 26], [4.1, 0.3, 36]]);

// ── partitura ───────────────────────────────────────────────────────────────
const parse = s => s.trim().split(/\s+/).map(x => { const [n, d] = x.split(':'); return [n === '-' ? null : midi(n), +d]; });
const Q = { '6': [0, 4, 7, 9], '7': [0, 4, 7, 10], m7: [0, 3, 7, 10], maj7: [0, 4, 7, 11], m6: [0, 3, 7, 9], m7b5: [0, 3, 6, 10], '7b9': [1, 4, 7, 10], m: [0, 3, 7, 12], '': [0, 4, 7, 12] };
const chord = s => { const m = /^([A-G][#b]?)(.*)$/.exec(s); return { root: midi(m[1] + '2'), q: Q[m[2]] }; };
const voice = (c, lo) => c.q.map(i => { let n = c.root + i; while (n < lo) n += 12; return n; }).sort((a, b) => a - b);
class Song {
  constructor(bpm, bars, swing = 0.5) { this.e = 30 / bpm; this.sw = swing; this.bars = bars; this.mix = new Mix(bars * 8 * this.e, true); }
  t(eighth) { const k = Math.floor(eighth), f = eighth - k, pair = Math.floor(k / 2) * 2; const on = pair + (k % 2 ? this.sw * 2 : 0), nx = k % 2 ? pair + 2 : pair + this.sw * 2; return (on + (nx - on) * f) * this.e; }
  hit(b, eighth, g, pan = 0, send = 0.2, loose = 0.006) { this.mix.add(b, this.t(eighth) + rr(-loose, loose), g * rr(0.9, 1.06), pan, send); }
  tune(bar, score, inst, g, pan, send, tr = 0, leg = 0.94) { let p = bar * 8; for (const [n, d] of parse(score)) { if (n !== null) { const len = (this.t(p + d) - this.t(p)) * leg; const acc = p % 8 === 0 ? 1.06 : p % 2 ? 0.93 : 1; this.mix.add(inst(n + tr, len, 0.62 * acc), this.t(p) + rr(-0.004, 0.011), g, pan, send); } p += d; } }
}
const DIA = {
  A: 'C6 A7 Dm7 G7 C6 C7 Fmaj7/Fm6 C6/G7', B: 'Fmaj7 Fm6 Em7 A7 D7 D7 Dm7 G7',
  mA: '-:1 E5:1 G5:1 A5:2 G5:1 E5:2  C#5:1 E5:1 G5:2 F5:1 E5:3  -:1 D5:1 F5:1 A5:2 F5:1 D5:2  B4:1 D5:1 F5:2 E5:1 D5:3  -:1 E5:1 G5:1 C6:2 B5:1 G5:2  Bb5:3 A5:1 G5:2 E5:2  A5:3 G5:1 Ab5:3 F5:1  E5:2 C5:2 -:1 D5:1 B4:2',
  mA2: '-:1 E5:1 G5:1 A5:2 G5:1 E5:2  C#5:1 E5:1 G5:2 Bb5:1 A5:3  -:1 A5:1 F5:1 D5:2 E5:1 F5:2  G5:1 F5:1 D5:2 B4:1 D5:3  -:1 E5:1 G5:1 C6:2 D6:1 C6:2  Bb5:3 A5:1 G5:2 E5:2  A5:3 G5:1 Ab5:3 F5:1  E5:1 D5:1 C5:4 -:2',
  mB: 'C6:3 A5:1 F5:2 A5:2  C6:3 Ab5:1 F5:2 Ab5:2  B5:3 G5:1 E5:2 G5:2  A5:2 C#6:1 B5:1 A5:2 G5:2  F#5:3 A5:1 C6:2 A5:2  F#5:1 G5:1 A5:2 F#5:1 D5:3  F5:3 A5:1 C6:2 A5:2  G5:2 F5:1 D5:1 B4:2 D5:2' };
const NOITE = {
  A: 'Am6 Am6 Dm6 Am6 F7 E7 Am6 E7b9', B: 'Dm7 G7 Cmaj7 Fmaj7 Bm7b5 E7 Am6 E7',
  mA: 'A4:1 C5:1 E5:2 F#5:1 E5:1 -:2  A4:1 C5:1 E5:1 G#5:1 A5:2 -:2  F5:1 A5:1 D5:2 B4:1 D5:1 -:2  C5:2 B4:1 A4:1 E4:2 -:2  A5:3 G5:1 F5:1 Eb5:1 C5:2  B4:1 D5:1 G#4:2 B4:1 E5:3  C5:1 B4:1 A4:2 F#4:1 A4:1 -:2  G#4:2 B4:1 D5:1 F5:2 E5:2',
  mB: 'F5:3 E5:1 D5:4  B4:3 D5:1 G5:4  E5:3 D5:1 C5:4  A4:3 C5:1 E5:4  D5:3 C5:1 B4:2 F5:2  E5:3 D5:1 G#4:4  A4:1 B4:1 C5:1 E5:1 A5:4  G#5:3 F5:1 E5:2 D5:2' };
const ALFA = {
  A: 'Em Em D C Em Em F B7', B: 'Em G D A C G F#m7b5 B7',
  mA: 'E4:3 G4:1 A4:2 Bb4:1 B4:1  E5:4 D5:2 B4:2  A4:3 F#4:1 D4:2 F#4:2  G4:3 E4:1 C4:2 E4:2  E4:3 G4:1 A4:2 Bb4:1 B4:1  E5:2 G5:2 F#5:2 D5:2  F5:3 E5:1 C5:2 A4:2  B4:2 D#5:2 F#5:2 A5:2',
  mB: 'B4:1 E5:1 G5:1 F#5:1 E5:2 B4:2  D5:1 G5:1 B5:1 A5:1 G5:2 D5:2  F#5:1 A5:1 D6:2 C#6:1 B5:1 A5:2  C#5:1 E5:1 A5:2 G5:1 F#5:1 E5:2  E5:1 G5:1 C6:2 B5:1 A5:1 G5:2  D5:1 G5:1 B5:2 A5:1 G5:1 F#5:2  A5:1 G5:1 F#5:1 E5:1 C5:2 A5:2  B5:2 A5:1 F#5:1 D#5:2 B4:2' };
const bars = s => s.split(' ').map(b => { const h = b.split('/').map(chord); return [h[0], h[1] || h[0]]; });

function dia(name, bpm, full) {
  const form = ['A', 'A', 'B', 'A'], s = new Song(bpm, 32, 0.52);
  form.forEach((sec, k) => { const b0 = k * 8;
    bars(DIA[sec]).forEach(([c1, c2], b) => { const p = (b0 + b) * 8, at = e => (e >= 4 ? c2 : c1);
      const pat = b % 2 ? [1, 3, 6] : [0, 3, 4, 7];                       // levada de bossa em dois compassos
      for (const e of pat) { const vs = voice(at(e), 52), len = rr(0.22, 0.34); vs.forEach((n, i) => s.mix.add(pluck(n, len, rr(0.42, 0.58), { bright: 0.42 }), s.t(p + e) + i * 0.007 + rr(0, 0.006), 0.27, -0.28, 0.22)); }
      if (full) { const r = c1.root, r2 = c2.root; s.hit(bass(r, 0.42), p, 0.55, 0, 0.05); s.hit(bass(c2 === c1 ? r + 7 - (r > 45 ? 12 : 0) : r2, 0.34, 0.8), p + 4, 0.5, 0, 0.05); s.hit(bass(c2 === c1 ? r + 7 - (r > 45 ? 12 : 0) : r2, 0.12, 0.6), p + 3, 0.35, 0, 0.05); if (b % 2) s.hit(bass(r + 12, 0.12, 0.5), p + 7, 0.3, 0, 0.05); }
      else { s.hit(pluck(c1.root, 0.9, 0.6), p, 0.42, -0.2, 0.25); s.hit(pluck(c2.root + (c1 === c2 ? 7 : 0), 0.8, 0.5), p + 4, 0.36, -0.2, 0.25); }
      if (full) { for (let e = 0; e < 8; e += 0.5) s.hit(shaker(e % 2 === 1 ? 0.34 : e % 1 ? 0.13 : 0.2), p + e, 0.34, 0.42, 0.1, 0.004); s.hit(kick(0.5, 80, 52, 13), p, 0.5, 0, 0.08); s.hit(kick(0.62, 78, 50, 8), p + 4, 0.55, 0, 0.1); s.hit(kick(0.3, 80, 52, 14), p + 3, 0.4, 0, 0.08);
        for (const e of (b % 2 ? [2, 4] : [0, 3, 6])) s.hit(rim(0.4), p + e, 0.30, 0.2, 0.25); if (sec === 'B') for (const e of [0, 1, 2, 3, 4, 5, 6, 7]) s.hit(tri(e % 4 === 2, 0.10), p + e, 0.35, -0.5, 0.3); }
    });
    const lead = sec === 'B' ? (n, d, v) => (full ? sum(gain(vibes(n, d, v * 0.8), 0.8), pluck(n, d, v * 0.7, { bright: 0.6 })) : pluck(n, d + 0.3, v, { bright: 0.55 })) : flute;
    s.tune(b0, k === 0 ? DIA.mA : sec === 'B' ? DIA.mB : DIA.mA2, lead, full ? 0.31 : 0.34, 0.12, 0.42);
    if (full && k === 3) s.tune(b0, DIA.mA2, (n, d, v) => vibes(n, d, v * 0.6), 0.22, -0.35, 0.4, -12);
    if (sec === 'B') bars(DIA.B).forEach(([c], b) => voice(c, 57).slice(0, 3).forEach((n, i) => s.mix.add(strings(n, 8 * s.e * 0.98, 0.45, 0.5), s.t((b0 + b) * 8), 0.32, (i - 1) * 0.5, 0.5)));
  });
  s.mix.verb(0.80, 0.4).save(name);
}
function noite() {
  const s = new Song(94, 32, 0.62), form = ['A', 'B', 'A', 'B'];
  form.forEach((sec, k) => { const b0 = k * 8;
    bars(NOITE[sec]).forEach(([c], b) => { const p = (b0 + b) * 8, r = c.root - (c.root > 45 ? 12 : 0), v = voice(c, 57);
      const walk = [r, r + c.q[1 % 4], r + 7, r + (b % 2 ? 11 : 9)]; walk.forEach((n, i) => s.hit(bass(n, 0.36, i ? 0.7 : 0.9), p + i * 2, 0.52, 0, 0.08));
      [[1, 0], [2, 1], [3, 2], [5, 1], [6, 3], [7, 2]].forEach(([e, i]) => s.hit(pluck(v[i % v.length], 0.07, 0.55, { bright: 0.5, mute: 45, sus: 0.6 }), p + e, 0.40, -0.42 + 0.16 * i, 0.42));
      if (sec === 'B' || k > 1) v.slice(0, 3).forEach((n, i) => s.mix.add(strings(n, 8 * s.e * 0.97, 0.4, 0.6), s.t(p), 0.26, (i - 1) * 0.6, 0.55));
      for (const e of [2, 6]) s.hit(brush(0.32), p + e, 0.34, 0.25, 0.25); for (let e = 0; e < 8; e++) s.hit(shaker(e % 2 ? 0.10 : 0.17, 0.035), p + e, 0.28, 0.45, 0.15); s.hit(kick(0.4, 70, 45, 11), p, 0.42, 0, 0.1); if (b % 4 === 3) s.hit(agogo(false, 0.14), p + 7, 0.3, 0.5, 0.5);
      if (b % 8 === 7) [0, 1, 2, 3].forEach(i => s.hit(marimba(v[i % v.length] + 12, 0.4), p + 4 + i, 0.26, 0.4, 0.4));
    });
    s.tune(b0, NOITE['m' + sec], sec === 'A' ? clar : (n, d, v) => sum(gain(flute(n, d, v), 0.8), gain(vibes(n, d, v * 0.5), 0.5)), 0.38, 0.1, 0.45, 0, sec === 'A' ? 0.78 : 0.96);
  });
  s.mix.verb(0.86, 0.35).save('noite');
}
function alfa() {
  const s = new Song(148, 32, 0.5), form = ['A', 'B', 'A', 'B'];
  form.forEach((sec, k) => { const b0 = k * 8, big = k > 1;
    bars(ALFA[sec]).forEach(([c], b) => { const p = (b0 + b) * 8, r = c.root - (c.root > 47 ? 12 : 0), v = voice(c, 52);
      [0, 0, 12, 0, 10, 0, 7, 10].forEach((o, e) => { s.hit(bass(r + o, 0.13, e % 4 ? 0.7 : 1), p + e, 0.25, 0, 0.05, 0.003); s.hit(brass(r + 12 + (o > 9 ? o - 12 : o), 0.10, e === 0 || e === 3 || e === 6 ? 0.7 : 0.4), p + e, 0.17, -0.35, 0.2, 0.003); });
      for (const e of [0, 3]) s.hit(kick(1, 130, 48, 8), p + e, 0.55, 0, 0.12, 0.003); s.hit(kick(0.7, 130, 48, 10), p + 6, 0.38, 0, 0.1, 0.003);   // zabumba do baião: 3+3+2
      for (const e of [2, 6]) s.hit(snare(0.6), p + e, 0.42, 0.1, 0.25, 0.003); for (let e = 0; e < 8; e += 0.5) s.hit(tri(e % 2 === 1, 0.10), p + e, 0.30, 0.55, 0.2, 0.003);
      if (big) { s.hit(tom(41, 0.9), p, 0.5, -0.4, 0.4); [4.5, 5, 5.5, 7, 7.5].forEach((e, i) => s.hit(tom(45 + i, 0.6), p + e, 0.30, -0.4 + i * 0.2, 0.35)); }
      v.slice(0, 3).forEach((n, i) => s.mix.add(strings(n + 12, 8 * s.e * 0.98, big ? 0.6 : 0.4, 0.08), s.t(p), 0.30, (i - 1) * 0.6, 0.45)); if (b === 7) for (let e = 4; e < 8; e += 0.5) s.hit(snare(0.3 + e * 0.05), p + e, 0.4, 0, 0.3);
    });
    if (sec === 'A') { s.tune(b0, ALFA.mA, brass, 0.36, 0.15, 0.4, 0, 0.9); if (big) s.tune(b0, ALFA.mA, brass, 0.24, -0.3, 0.4, -12, 0.9); } else { s.tune(b0, ALFA.mB, reed, 0.42, 0.12, 0.35, 0, 0.88); if (big) s.tune(b0, ALFA.mB, flute, 0.20, -0.35, 0.45, 12, 0.88); }
  });
  s.mix.verb(0.80, 0.4).save('alfa');
}
function luta(name, bpm, sw, prog) {   // camada que entra por cima quando a briga começa; mesmo compasso da música
  const s = new Song(bpm, 32, sw), all = prog.flatMap(bars);
  all.forEach(([c], b) => { const p = b * 8, r = c.root - (c.root > 45 ? 12 : 0);
    for (const e of [0, 3, 4, 7]) s.hit(tom(e % 4 ? 43 : 38, 0.85), p + e, 0.36, -0.2, 0.3, 0.004); for (const e of [1.5, 2, 5, 5.5, 6]) s.hit(tom(50 + (e * 2) % 5, 0.5), p + e, 0.30, 0.35, 0.3, 0.004);
    for (let e = 0; e < 8; e += 0.5) s.hit(shaker(e % 1 ? 0.2 : 0.34), p + e, 0.36, 0.5, 0.1, 0.003); for (const e of [2, 6]) s.hit(snare(0.4), p + e, 0.32, 0, 0.25, 0.004);
    for (let e = 0; e < 8; e++) s.hit(brass(r + 12, 0.09, e % 3 ? 0.35 : 0.6), p + e, 0.13, -0.4, 0.25, 0.004); if (b % 4 === 3) [6, 6.5, 7, 7.5].forEach((e, i) => s.hit(tom(52 - i * 3, 0.9), p + e, 0.45, 0.5 - i * 0.3, 0.35)); if (b % 2) for (const e of [1, 4]) s.hit(agogo(e > 2, 0.22), p + e, 0.3, 0.45, 0.35); });
  s.mix.verb(0.76, 0.45).save(name);
}

// ── efeitos ─────────────────────────────────────────────────────────────────
const fx = (name, sec, build, room = 0.7, peak = 0.86) => () => { const m = new Mix(sec, false); build(m); m.verb(room, 0.4).save(name, peak); };
const whoosh = (d, f0, f1, v = 1, q = 1.4) => filt(map(d, t => (rnd() * 2 - 1) * Math.sin(Math.PI * Math.min(1, t / d)) ** 1.6 * v), 'bp', t => f0 + (f1 - f0) * (t / d), q);
const harp = (m, ns, gap, v = 0.6, o = {}) => ns.forEach((n, i) => m.add(pluck(typeof n === 'string' ? midi(n) : n, o.d ?? 0.7, v * (0.85 + 0.15 * i / ns.length), { bright: o.b ?? 0.6 }), (o.at ?? 0) + i * gap + rr(0, 0.005), 0.55, -0.4 + 0.8 * i / ns.length, 0.6));
const metal = (f, d, v, dc = 10) => modal(f, d, v, [[1, 1, dc], [1.48, 0.7, dc * 1.2], [2.13, 0.6, dc * 1.5], [2.9, 0.45, dc * 2], [4.2, 0.3, dc * 2.6], [5.7, 0.2, dc * 3.4]]);
const choir = (m, d, v) => { const x = strings(m, d, 1, 0.12); return sum(gain(filt(x, 'bp', 700, 4), 0.9), gain(filt(x, 'bp', 1150, 5), 0.7), gain(filt(x, 'bp', 2700, 6), 0.35), gain(x, 0.15)).map(y => y * v * 2.2); };
const S = {};
const vary = (name, k, f) => { for (let i = 1; i <= k; i++) S[name + '_' + i] = f(i, name + '_' + i); };
vary('sword', 3, (i, n) => fx(n, 0.55, m => { m.add(whoosh(0.17, 900 + i * 150, 3600, 1, 1.1), 0, 0.9, -0.15, 0.25); m.add(metal(1450 + i * 170, 0.4, 0.22, 16), 0.055, 0.5, 0.1, 0.5); m.add(kick(0.4, 160, 80, 26), 0.06, 0.5); }));
vary('bow', 3, (i, n) => fx(n, 0.4, m => { m.add(pluck(52 + i * 2, 0.10, 0.9, { bright: 0.75, mute: 40, sus: 0.5 }), 0, 0.9, 0, 0.3); m.add(whoosh(0.13, 2600, 1400, 0.5), 0.02, 0.6, 0.1, 0.2); m.add(pluck(76 + [0, 3, 7][i - 1], 0.25, 0.4, { bright: 0.7 }), 0.01, 0.3, 0.1, 0.5); }));
vary('light', 3, (i, n) => fx(n, 0.8, m => { const b = [79, 83, 86][i - 1]; m.add(bell(b, 0.5, 0.7), 0, 0.6, 0, 0.6); m.add(bell(b + 7, 0.3, 0.6), 0.045, 0.5, 0.2, 0.6); m.add(whoosh(0.2, 3000, 6500, 0.25), 0, 0.5, 0, 0.3); }));
vary('hit', 4, (i, n) => fx(n, 0.22, m => { m.add(kick(0.9, 210 + i * 25, 85 + i * 8, 24), 0, 0.9, 0, 0.1); m.add(filt(map(0.07, t => (rnd() * 2 - 1) * Math.exp(-t * 75)), 'bp', 900 + i * 260, 0.8), 0, 0.8, rr(-0.2, 0.2), 0.12); }, 0.5));
vary('pickup', 4, (i, n) => fx(n, 0.5, m => { const b = 88 + [0, 2, 4, 7][i - 1]; m.add(metal(hz(b), 0.35, 0.5, 13), 0, 0.5, 0, 0.35); m.add(metal(hz(b + 5), 0.4, 0.5, 11), 0.055, 0.55, 0.15, 0.35); }));
Object.assign(S, {
  chord: fx('chord', 1.1, m => { harp(m, ['E4', 'B4', 'E5', 'G5', 'B5', 'E6'], 0.022, 0.9, { b: 0.8 }); m.add(whoosh(0.25, 1200, 5000, 0.6), 0.02, 0.6, 0, 0.3); }),
  fire: fx('fire', 0.9, m => { m.add(whoosh(0.55, 300, 1700, 1.2, 0.8), 0, 1, 0, 0.3); m.add(filt(map(0.6, t => (rnd() * 2 - 1) * Math.exp(-t * 6) * (rnd() > 0.93 ? 2.4 : 0.35)), 'bp', 2100, 0.8), 0.05, 0.45, 0.1, 0.3); m.add(kick(0.7, 120, 45, 7), 0, 0.6); }),
  charge: fx('charge', 1.7, m => { [40, 47, 52, 59].forEach((n, i) => m.add(strings(n, 1.4, 0.9, 1.2), 0, 0.6, i * 0.3 - 0.45, 0.5)); m.add(filt(map(1.55, t => (rnd() * 2 - 1) * (t / 1.55) ** 2), 'bp', t => 300 + 3800 * (t / 1.55) ** 2, 2), 0, 0.7, 0, 0.4); }),
  explode: fx('explode', 2.2, m => { m.add(kick(1.4, 170, 28, 2.6), 0, 1.1, 0, 0.2); m.add(filt(map(1.6, t => (rnd() * 2 - 1) * Math.exp(-t * 3.2)), 'lp', t => 200 + 6500 * Math.exp(-t * 5), 0.7), 0, 1.1, 0, 0.5); m.add(filt(map(1.2, t => (rnd() * 2 - 1) * Math.exp(-t * 4) * (rnd() > 0.96 ? 3 : 0.1)), 'bp', 1500, 0.9), 0.12, 0.6, 0.2, 0.4); }, 0.86),
  boom: fx('boom', 0.9, m => { m.add(kick(1.1, 150, 40, 6), 0, 1, 0, 0.15); m.add(filt(map(0.6, t => (rnd() * 2 - 1) * Math.exp(-t * 9)), 'lp', t => 250 + 4200 * Math.exp(-t * 11), 0.8), 0, 0.9, 0, 0.3); }),
  shield: fx('shield', 1.4, m => { [57, 64, 69].forEach((n, i) => m.add(choir(n, 0.6, 0.5), 0, 0.7, i * 0.5 - 0.5, 0.6)); m.add(metal(620, 1.0, 0.45, 5), 0, 0.5, 0, 0.6); m.add(bell(81, 0.3), 0.06, 0.4, 0.2, 0.6); }, 0.84),
  taunt: fx('taunt', 1.0, m => { for (const [n, at] of [[45, 0], [52, 0.14]]) { m.add(brass(n, at ? 0.5 : 0.12, 1), at, 0.8, 0, 0.4); m.add(brass(n + 7, at ? 0.5 : 0.12, 0.8), at, 0.5, 0.3, 0.4); } m.add(kick(0.8, 120, 50, 9), 0, 0.6); m.add(metal(420, 0.5, 0.3, 12), 0.14, 0.4, -0.2, 0.4); }),
  holy: fx('holy', 1.9, m => { [60, 67, 72, 76].forEach((n, i) => m.add(choir(n, 0.9, 0.5), 0, 0.7, i * 0.4 - 0.6, 0.7)); harp(m, ['C5', 'G5', 'C6', 'E6', 'G6'], 0.045, 0.6, { b: 0.8 }); m.add(whoosh(0.5, 5000, 1200, 0.5), 0, 0.4, 0, 0.5); m.add(kick(0.7, 110, 45, 7), 0.02, 0.5); }, 0.87),
  hymn: fx('hymn', 2.1, m => { for (const [ns, at, d] of [[[55, 62, 67, 71], 0, 0.20], [[55, 62, 67, 74], 0.24, 0.12], [[60, 64, 67, 76], 0.42, 0.95]]) ns.forEach((n, i) => m.add(brass(n, d, 0.8), at, 0.45, i * 0.4 - 0.6, 0.5)); harp(m, ['C5', 'E5', 'G5', 'C6'], 0.05, 0.6, { at: 0.44 }); [0, 0.24, 0.42].forEach(t => m.add(tom(41, 0.8), t, 0.6, 0, 0.3)); }, 0.84),
  march: fx('march', 1.6, m => { 'G5 A5 B5 D6 G6'.split(' ').forEach((n, i) => m.add(flute(midi(n), i === 4 ? 0.5 : 0.085, 0.8), i * 0.095, 0.55, 0.1, 0.5)); [0, 0.19, 0.38].forEach(t => m.add(shaker(0.6), t, 0.5, -0.3, 0.2)); harp(m, ['G4', 'D5', 'G5'], 0.03, 0.6, { at: 0.38 }); }),
  heal: fx('heal', 1.8, m => { harp(m, ['C5', 'E5', 'G5', 'B5', 'D6', 'G6'], 0.055, 0.65, { b: 0.55, d: 1.0 }); [67, 72, 76].forEach((n, i) => m.add(choir(n, 0.6, 0.3), 0.05, 0.5, i * 0.5 - 0.5, 0.7)); m.add(bell(91, 0.25), 0.33, 0.4, 0.2, 0.7); }, 0.86),
  ice: fx('ice', 1.3, m => { m.add(whoosh(0.3, 6000, 2200, 0.8), 0, 0.7, 0, 0.3); for (let i = 0; i < 16; i++) m.add(modal(rr(2300, 7200), 0.35, rr(0.12, 0.3), [[1, 1, 16], [2.3, 0.5, 26]]), rr(0, 0.3) ** 1.2, 0.5, rr(-0.7, 0.7), 0.5); m.add(kick(0.6, 180, 60, 13), 0, 0.6); }),
  ley: fx('ley', 2.4, m => { [45, 52, 57, 60, 64].forEach((n, i) => m.add(strings(n, 1.5, 0.9, 0.35), i * 0.07, 0.6, i * 0.35 - 0.7, 0.6)); harp(m, ['A5', 'C6', 'E6', 'A6'], 0.09, 0.45, { at: 0.15, b: 0.8 }); m.add(whoosh(0.9, 200, 900, 0.9, 1), 0, 0.6, 0, 0.5); }, 0.88),
  attack: fx('attack', 0.35, m => m.add(whoosh(0.24, 500, 1900, 1, 0.9), 0, 1, 0, 0.2)),
  hurt: fx('hurt', 0.5, m => { m.add(kick(1, 190, 62, 13), 0, 0.9); m.add(filt(map(0.12, t => (rnd() * 2 - 1) * Math.exp(-t * 34)), 'bp', 620, 1), 0, 0.9, 0, 0.2); m.add(clar(62, 0.1, 0.6), 0.02, 0.35, 0, 0.2); m.add(clar(57, 0.12, 0.6), 0.09, 0.35, 0, 0.2); }),
  craft: fx('craft', 1.5, m => { harp(m, ['G4', 'C5', 'E5', 'G5', 'C6'], 0.05, 0.75); m.add(bell(84, 0.4), 0.22, 0.5, 0.15, 0.6); m.add(marimba(72, 0.6), 0.0, 0.5, -0.2, 0.3); }),
  click: fx('click', 0.14, m => m.add(marimba(79, 0.8).slice(0, 5500), 0, 1, 0, 0.1), 0.4),
  deny: fx('deny', 0.3, m => { m.add(marimba(55, 0.8), 0, 0.8, 0, 0.1); m.add(marimba(51, 0.8), 0.085, 0.8, 0, 0.1); }, 0.4),
  clank: fx('clank', 0.8, m => { m.add(metal(510, 0.6, 0.8, 9), 0, 0.7, -0.1, 0.3); m.add(metal(690, 0.4, 0.5, 14), 0.11, 0.5, 0.2, 0.3); m.add(filt(noise(0.05), 'bp', 2400, 1), 0, 0.5); for (let i = 0; i < 5; i++) m.add(metal(rr(1500, 3000), 0.12, 0.2, 40), 0.08 + i * 0.05, 0.3, rr(-0.5, 0.5), 0.3); }),
  boss_roar: fx('boss_roar', 2.3, m => { let p = 0; const g = map(1.7, t => { const f = 62 + 46 * Math.sin(Math.PI * Math.min(1, t / 1.5)) ** 0.7 + 7 * Math.sin(t * 171); p += f / SR; return (((p % 1) * 2 - 1) * 0.8 + (rnd() * 2 - 1) * 0.35) * Math.min(1, t / 0.07) * Math.min(1, (1.7 - t) / 0.6); }); m.add(sum(gain(filt(g, 'bp', t => 420 + 330 * Math.sin(Math.PI * t / 1.7), 3), 1.2), gain(filt(g, 'bp', 1050, 3), 0.6), gain(filt(g, 'lp', 210), 0.9)).map(x => Math.tanh(x * 2.2)), 0, 1, 0, 0.45); m.add(kick(1, 90, 32, 3), 0, 0.7); }, 0.86),
  vitoria: fx('vitoria', 5.2, m => { 'E5:1 G5:1 C6:2 A5:1 C6:1 D6:2 E6:6'.split(' ').reduce((t, x) => { const [n, d] = x.split(':'); const l = d * 0.19; m.add(flute(midi(n), l * 0.95, 0.8), t, 0.4, 0.1, 0.5); m.add(brass(midi(n) - 12, l * 0.9, 0.7), t, 0.35, -0.2, 0.5); return t + l; }, 0); [['C', 0], ['F', 0.76], ['G', 1.14], ['C', 1.52]].forEach(([c, t]) => { voice(chord(c), 50).forEach((n, i) => m.add(pluck(n, 0.8, 0.7), t + i * 0.012, 0.4, -0.2, 0.4)); m.add(bass(chord(c).root, 0.5), t, 0.5); m.add(tom(41, 0.9), t, 0.5); }); harp(m, ['C5', 'E5', 'G5', 'C6', 'E6', 'G6'], 0.06, 0.6, { at: 1.6 }); }, 0.86),
  derrota: fx('derrota', 3.6, m => { 'E5:2 D#5:2 D5:2 C5:5'.split(' ').reduce((t, x) => { const [n, d] = x.split(':'); const l = d * 0.2; m.add(clar(midi(n) - 12, l * 0.96, 0.8), t, 0.6, 0, 0.5); return t + l; }, 0); ['Am6', 'Fm6'].forEach((c, k) => voice(chord(c), 48).forEach((n, i) => m.add(pluck(n, 1.4, 0.6), k * 1.2 + i * 0.05, 0.4, 0, 0.5))); m.add(tom(36, 0.8), 1.2, 0.5, 0, 0.4); }, 0.86),
  dia: () => dia('dia', 108, true), menu: () => dia('menu', 88, false), noite, alfa,
  dia_luta: () => luta('dia_luta', 108, 0.52, [DIA.A, DIA.A, DIA.B, DIA.A]), noite_luta: () => luta('noite_luta', 94, 0.62, [NOITE.A, NOITE.B, NOITE.A, NOITE.B]),
});
const want = ONLY.length ? Object.keys(S).filter(k => ONLY.some(o => o === 'efeitos' ? !['dia', 'menu', 'noite', 'alfa', 'dia_luta', 'noite_luta'].includes(k) : k === o)) : Object.keys(S);
fs.mkdirSync(OUT, { recursive: true }); for (const k of want) { seed = 7 + [...k].reduce((a, c) => a * 31 + c.charCodeAt(0) & 0xfffff, 1); S[k](); }
