// Crea las texturas de la calle y del local (dibujadas con fórmulas, sin fotos ni descargas).
// Uso: node tools/crear_texturas.js   ->  game/assets/textures/<nombre>.png y <nombre>_n.png (relieve)
// Todas se repiten sin costura. Las claras se tiñen en el juego con el color de cada pieza.
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const N = 512, OUT = path.join(__dirname, '../game/assets/textures');
fs.mkdirSync(OUT, { recursive: true });

function png(file, w, h, ch, data) {
  const raw = Buffer.alloc((w * ch + 1) * h);
  for (let y = 0; y < h; y++) data.copy(raw, y * (w * ch + 1) + 1, y * w * ch, (y + 1) * w * ch);
  const chunk = (t, d) => {
    const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(b.length + 8);
    o.writeUInt32BE(d.length, 0); b.copy(o, 4); o.writeUInt32BE(zlib.crc32(b) >>> 0, b.length + 4);
    return o;
  };
  const ih = Buffer.alloc(13);
  ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = ch === 4 ? 6 : 2;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}

// Números al azar repetibles y ruido suave que se repite cada `p` celdas.
const rnd = (x, y, s = 0) => { let h = (x * 374761393 + y * 668265263 + s * 1274126177) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
const mod = (a, b) => ((a % b) + b) % b, sm = t => t * t * (3 - 2 * t);
function noise(u, v, px, py, s) {
  const x = u * px, y = v * py, i = Math.floor(x), j = Math.floor(y), a = sm(x - i), b = sm(y - j);
  const r = (m, n) => rnd(mod(m, px), mod(n, py), s);
  return (r(i, j) * (1 - a) + r(i + 1, j) * a) * (1 - b) + (r(i, j + 1) * (1 - a) + r(i + 1, j + 1) * a) * b;
}
const fbm = (u, v, p, s, o = 4, q = p) => { let t = 0, k = 0.5, w = 0; for (let i = 0; i < o; i++) { t += k * noise(u, v, p << i, q << i, s + i); w += k; k /= 2; } return t / w; };
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));

function make(name, fn, strength) {
  const c = Buffer.alloc(N * N * 3), h = new Float32Array(N * N);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const r = fn((x + 0.5) / N, (y + 0.5) / N); // [r, g, b, altura]
    for (let k = 0; k < 3; k++) c[(y * N + x) * 3 + k] = Math.round(clamp(r[k]) * 255);
    h[y * N + x] = r[3];
  }
  png(path.join(OUT, name + '.png'), N, N, 3, c);
  const n = Buffer.alloc(N * N * 3), H = (x, y) => h[mod(y, N) * N + mod(x, N)];
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const dx = (H(x - 1, y) - H(x + 1, y)) * strength, dy = (H(x, y + 1) - H(x, y - 1)) * strength;
    const l = Math.hypot(dx, dy, 1);
    [dx, dy, 1].forEach((q, k) => n[(y * N + x) * 3 + k] = Math.round((q / l * 0.5 + 0.5) * 255));
  }
  png(path.join(OUT, name + '_n.png'), N, N, 3, n);
}
const grey = (g, h) => [g, g, g, h];

// Ladrillo: 4 de ancho x 12 hiladas por baldosa, trabados.
make('ladrillo', (u, v) => {
  const row = Math.floor(v * 12), x = u * 4 + (row % 2) * 0.5, col = mod(Math.floor(x), 4);
  const fx = x - Math.floor(x), fy = v * 12 - row, wob = (fbm(u, v, 16, 3) - 0.5) * 0.05;
  const e = Math.min(Math.min(fx, 1 - fx) * 3, Math.min(fy, 1 - fy)) + wob;
  const b = sm(clamp((e - 0.05) / 0.07)), n = fbm(u, v, 24, 9), t = 0.72 + rnd(col, row, 5) * 0.24 + (n - 0.5) * 0.22;
  const m = 0.9 + (n - 0.5) * 0.15;
  return [m + (t - m) * b, m + (t * 0.97 - m) * b, m + (t * 0.94 - m) * b, b * 0.8 + n * 0.3];
}, 5);
make('revoque', (u, v) => { const a = fbm(u, v, 4, 1, 3), b = fbm(u, v, 48, 2, 3); return grey(0.88 + (a - 0.5) * 0.12 + (b - 0.5) * 0.1, b); }, 3);
// Tejas: 8 columnas x 8 filas, con canto redondeado.
make('tejas', (u, v) => {
  const row = Math.floor(v * 8), x = u * 8 + (row % 2) * 0.5, col = mod(Math.floor(x), 8), fx = x - Math.floor(x), fy = v * 8 - row;
  const arch = Math.sqrt(clamp(1 - Math.pow(fx * 2 - 1, 2))), low = clamp((fy - 0.82 - arch * 0.16) / 0.03);
  const n = fbm(u, v, 16, 4), t = 0.68 + rnd(col, row, 8) * 0.26 + (n - 0.5) * 0.2;
  const k = t * (0.55 + 0.45 * clamp(fy * 5)) * (0.7 + 0.3 * Math.sqrt(arch)) * (1 - low * 0.55);
  return grey(k, fy * 0.8 * (1 - low) + arch * 0.6 + n * 0.1);
}, 4);
make('asfalto', (u, v) => { const a = fbm(u, v, 3, 1, 4), b = noise(u, v, 256, 256, 6), c = noise(u, v, 128, 128, 7); return grey(0.62 + (a - 0.5) * 0.35 + (b - 0.5) * 0.35 + (c > 0.86 ? 0.14 : 0), b * 0.6 + c * 0.4); }, 1.6);
make('baldosas', (u, v) => {
  const i = Math.floor(u * 4), j = Math.floor(v * 4), fx = u * 4 - i, fy = v * 4 - j, e = Math.min(fx, 1 - fx, fy, 1 - fy);
  const b = sm(clamp((e - 0.012) / 0.025)), n = fbm(u, v, 32, 3), a = fbm(u, v, 4, 8);
  return grey((0.4 + 0.45 * b) + (rnd(i, j, 2) - 0.5) * 0.1 * b + (n - 0.5) * 0.14 + (a - 0.5) * 0.12, b + n * 0.15);
}, 4);
// Tablas: 5 a lo ancho (v), con juntas alternadas y vetas a lo largo (u).
make('tablas', (u, v) => {
  const row = Math.floor(v * 5), x = mod(u + rnd(row, 0, 3), 1) * 2, col = Math.floor(x), fx = x - col, fy = v * 5 - row;
  const e = Math.min(Math.min(fx, 1 - fx) * 4, Math.min(fy, 1 - fy)), b = clamp((e - 0.008) / 0.02), id = rnd(col, row, 11);
  const w = fbm(u, v, 3, 20 + row * 7 + col, 3, 20), g = fbm(u, v, 4, 40 + row, 3, 96), ring = 0.5 + 0.5 * Math.sin((w * 9 + fy * 3) * 6.283);
  const t = (0.7 + id * 0.2 + (ring - 0.5) * 0.1 + (g - 0.5) * 0.22) * (0.45 + 0.55 * b);
  return [t, t * 0.965, t * 0.92, b * 0.8 + g * 0.15];
}, 3);
make('corteza', (u, v) => { const w = fbm(u, v, 4, 2, 3), r = Math.abs(noise(u + w * 0.12, v, 14, 4, 5) - 0.5) * 2, n = fbm(u, v, 24, 9, 3), k = clamp(r * 1.6); return [0.42 + 0.38 * k + (n - 0.5) * 0.2, 0.39 + 0.36 * k + (n - 0.5) * 0.2, 0.36 + 0.33 * k + (n - 0.5) * 0.2, k + n * 0.3]; }, 5);
make('pasto', (u, v) => { const a = fbm(u, v, 4, 1, 4), b = noise(u, v, 200, 70, 4), c = noise(u, v, 70, 200, 5), k = 0.6 + (a - 0.5) * 0.4 + (b + c - 1) * 0.3; return [k * (0.92 + a * 0.12), k, k * 0.8, b + c]; }, 1.5);

// Ramillete de hojas con fondo transparente (para las copas y los setos).
{
  const d = Buffer.alloc(N * N * 4), L = [];
  for (let i = 0; i < 150; i++) {
    const a = rnd(i, 1) * 6.283, r = Math.sqrt(rnd(i, 2)) * 0.41;
    L.push([0.5 + Math.cos(a) * r, 0.5 + Math.sin(a) * r, a + (rnd(i, 3) - 0.5) * 2, 0.045 + rnd(i, 4) * 0.03, 0.55 + 0.4 * (i / 150) + rnd(i, 5) * 0.1]);
  }
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const o = (y * N + x) * 4; let g = 0.55, al = 0;
    for (const [cx, cy, a, s, t] of L) {
      const px = (x / N - cx), py = (y / N - cy), q = (px * Math.cos(a) + py * Math.sin(a)) / s, p = (-px * Math.sin(a) + py * Math.cos(a)) / s;
      if (Math.abs(q) < 1 && Math.abs(p) < 0.5 * (1 - q * q) * (1 - q * 0.25)) { al = 1; g = t * (Math.abs(p) < 0.035 ? 1.12 : p > 0 ? 1 : 0.88); }
    }
    d[o] = clamp(g * 0.98) * 255; d[o + 1] = clamp(g) * 255; d[o + 2] = clamp(g * 0.8) * 255; d[o + 3] = al * 255;
  }
  png(path.join(OUT, 'hojas.png'), N, N, 4, d);
}
console.log(fs.readdirSync(OUT).filter(f => f.endsWith('.png')).join(' '));
