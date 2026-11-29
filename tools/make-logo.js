// CurseForge proje logosunu (docs/logo.png, 400x400) üretir. Kullanım: node tools/make-logo.js
//
// Intent: Logo da dokular gibi kodla çiziliyor; boyut ya da renk değişince betiği yeniden
// çalıştırmak yetiyor. Ek bir kütüphane gerekmiyor, PNG dosyası Node'un kendi zlib'iyle yazılıyor.
// Tasarım: koyu lacivert yuvarlak kare üstünde mavi bir konuşma balonu ve içinde üç nokta; altında
// eklentinin sekme stilini anımsatan üç kısa çizgi, ortadaki seçili sekme gibi parlak.
"use strict";
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const SIZE = 400;
const SUPERSAMPLE = 4;
const OUT_FILE = path.join(__dirname, "..", "docs", "logo.png");

function insideRounded(x, y, x0, y0, x1, y1, r) {
  if (x < x0 || x > x1 || y < y0 || y > y1) return false;
  const dx = Math.max(x0 + r - x, 0, x - (x1 - r));
  const dy = Math.max(y0 + r - y, 0, y - (y1 - r));
  return dx * dx + dy * dy <= r * r;
}
const insideCircle = (x, y, cx, cy, r) => (x - cx) ** 2 + (y - cy) ** 2 <= r * r;
function insideTriangle(x, y, a, b, c) {
  const side = (p, q) => (q[0] - p[0]) * (y - p[1]) - (q[1] - p[1]) * (x - p[0]);
  const s1 = side(a, b), s2 = side(b, c), s3 = side(c, a);
  return (s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0);
}
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);

// Katmanlar alttan üste; her biri (x, y) için renk döndürüyor ya da null (o noktada yok).
const BG_TOP = [27, 35, 51], BG_BOTTOM = [13, 17, 26];
const BLUE_TOP = [96, 178, 255], BLUE_BOTTOM = [44, 122, 224];
const WHITE = [255, 255, 255];
const DIM = [70, 86, 112];

const layers = [
  (x, y) => (insideRounded(x, y, 0, 0, SIZE, SIZE, 84) ? mix(BG_TOP, BG_BOTTOM, y / SIZE) : null),
  // Konuşma balonu ve kuyruğu
  (x, y) =>
    insideRounded(x, y, 78, 84, 322, 252, 52) || insideTriangle(x, y, [120, 236], [190, 236], [104, 300])
      ? mix(BLUE_TOP, BLUE_BOTTOM, (y - 84) / 216)
      : null,
  // Balonun içindeki üç nokta
  (x, y) =>
    insideCircle(x, y, 150, 168, 17) || insideCircle(x, y, 200, 168, 17) || insideCircle(x, y, 250, 168, 17)
      ? WHITE
      : null,
  // Sekme çizgileri: ortadaki seçili (mavi), yanlardakiler soluk
  (x, y) => (insideRounded(x, y, 92, 322, 172, 334, 6) || insideRounded(x, y, 268, 322, 308, 334, 6) ? DIM : null),
  (x, y) => (insideRounded(x, y, 184, 318, 256, 338, 10) ? BLUE_TOP : null),
];

function sample(x, y) {
  let color = null;
  for (const layer of layers) {
    const c = layer(x, y);
    if (c) color = c;
  }
  return color;
}

// Her pikseli 4x4 noktadan örnekleyip kenarları yumuşatıyoruz; arka planın dışı saydam.
const raw = Buffer.alloc(SIZE * (SIZE * 4 + 1));
let offset = 0;
for (let py = 0; py < SIZE; py++) {
  raw[offset++] = 0; // PNG satır filtresi: yok
  for (let px = 0; px < SIZE; px++) {
    let r = 0, g = 0, b = 0, hits = 0;
    for (let sy = 0; sy < SUPERSAMPLE; sy++) {
      for (let sx = 0; sx < SUPERSAMPLE; sx++) {
        const c = sample(px + (sx + 0.5) / SUPERSAMPLE, py + (sy + 0.5) / SUPERSAMPLE);
        if (c) { r += c[0]; g += c[1]; b += c[2]; hits++; }
      }
    }
    const total = SUPERSAMPLE * SUPERSAMPLE;
    raw[offset++] = hits ? Math.round(r / hits) : 0;
    raw[offset++] = hits ? Math.round(g / hits) : 0;
    raw[offset++] = hits ? Math.round(b / hits) : 0;
    raw[offset++] = Math.round((hits / total) * 255);
  }
}

const CRC_TABLE = new Uint32Array(256).map((_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});
function crc32(buf) {
  let c = 0xffffffff;
  for (const byte of buf) c = CRC_TABLE[(c ^ byte) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([length, body, crc]);
}
const header = Buffer.alloc(13);
header.writeUInt32BE(SIZE, 0);
header.writeUInt32BE(SIZE, 4);
header[8] = 8; // bit derinliği
header[9] = 6; // RGBA
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk("IHDR", header),
  chunk("IDAT", zlib.deflateSync(raw, { level: 9 })),
  chunk("IEND", Buffer.alloc(0)),
]);
fs.mkdirSync(path.dirname(OUT_FILE), { recursive: true });
fs.writeFileSync(OUT_FILE, png);
console.log("Wrote " + OUT_FILE + " (" + png.length + " bytes)");
