// Media klasöründeki tüm dokuları (TGA) üretir. Kullanım: node tools/make-media.js
//
// Intent: Dokuları bir çizim programında elle çizmek yerine kodla üretiyoruz. Böylece repoya
// katkı veren biri boyutu ya da köşe yuvarlaklığını değiştirmek isterse sayıyı değiştirip betiği
// yeniden çalıştırması yeterli; sonuç her seferinde birebir aynı çıkar.
// Hepsi beyaz çiziliyor; renk oyunda SetVertexColor / SetGradient ile veriliyor. Tek bir beyaz
// doku her renge boyanabildiği için renk başına ayrı dosya gerekmiyor.
// Biçim: 32x32, sıkıştırılmamış 32 bit TGA, sol alt köşeden başlayan satırlar (WoW bunu okuyor).
"use strict";
const fs = require("fs");
const path = require("path");

const SIZE = 32;
const SUPERSAMPLE = 4; // Her pikseli 4x4 noktadan örnekleyip kenarları yumuşatıyoruz.
const OUT_DIR = path.join(__dirname, "..", "Media");

function insideRounded(x, y, x0, y0, x1, y1, r) {
  if (x < x0 || x > x1 || y < y0 || y > y1) return false;
  const dx = Math.max(x0 + r - x, 0, x - (x1 - r));
  const dy = Math.max(y0 + r - y, 0, y - (y1 - r));
  return dx * dx + dy * dy <= r * r;
}

function insideCircle(x, y, cx, cy, r) {
  const dx = x - cx, dy = y - cy;
  return dx * dx + dy * dy <= r * r;
}

// Üçgenin içinde mi: üç kenarın hepsine göre aynı tarafta olmalı.
function insideTriangle(x, y, a, b, c) {
  const side = (p, q) => (q[0] - p[0]) * (y - p[1]) - (q[1] - p[1]) * (x - p[0]);
  const s1 = side(a, b), s2 = side(b, c), s3 = side(c, a);
  return (s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0);
}

function coverage(px, py, shape) {
  let hit = 0;
  for (let sy = 0; sy < SUPERSAMPLE; sy++) {
    for (let sx = 0; sx < SUPERSAMPLE; sx++) {
      const x = px + (sx + 0.5) / SUPERSAMPLE;
      const y = py + (sy + 0.5) / SUPERSAMPLE;
      if (shape(x, y)) hit++;
    }
  }
  return hit / (SUPERSAMPLE * SUPERSAMPLE);
}

// Şekiller. Koordinatlar sol üstten başlar, y aşağı doğru artar.

// Sekme hapı: yarıçapı 10 olan yuvarlak kare. Oyunda üç parçaya bölünüp yatay uzatılıyor.
const TAB_RADIUS = 10;
const TAB_BORDER = 2;
const tabFill = (x, y) => insideRounded(x, y, 0, 0, SIZE, SIZE, TAB_RADIUS);
const tabInner = (x, y) =>
  insideRounded(x, y, TAB_BORDER, TAB_BORDER, SIZE - TAB_BORDER, SIZE - TAB_BORDER, TAB_RADIUS - TAB_BORDER);
const tabBorder = (x, y) => tabFill(x, y) && !tabInner(x, y);

// Kapsül: yarıçapı 16 olan, yani tam daire. Oyunda ortadan ikiye bölünüp araya uzayan bir parça
// konunca uçları tam yarım daire olan "hap" şekli çıkıyor. "Kutu" stilinden daha yumuşak görünüyor.
const CAPSULE_RADIUS = SIZE / 2;
const capsuleFill = (x, y) => insideRounded(x, y, 0, 0, SIZE, SIZE, CAPSULE_RADIUS);
const capsuleInner = (x, y) =>
  insideRounded(x, y, TAB_BORDER, TAB_BORDER, SIZE - TAB_BORDER, SIZE - TAB_BORDER, CAPSULE_RADIUS - TAB_BORDER);
const capsuleBorder = (x, y) => capsuleFill(x, y) && !capsuleInner(x, y);

// Chat menüsü ikonu: içinde üç nokta boşluğu olan konuşma balonu. Noktalar delik olarak
// bırakıldı ki ikon arka planı olmadan, tek renk haliyle de "chat" diye okunsun.
const bubbleBody = (x, y) => insideRounded(x, y, 3, 5, 29, 23, 7);
const bubbleTail = (x, y) => insideTriangle(x, y, [8, 20], [16, 20], [6, 29]);
const bubbleDots = (x, y) =>
  insideCircle(x, y, 10, 14, 2.1) || insideCircle(x, y, 16, 14, 2.1) || insideCircle(x, y, 22, 14, 2.1);
const iconChat = (x, y) => (bubbleBody(x, y) || bubbleTail(x, y)) && !bubbleDots(x, y);

// Artı ikonu: uçları yuvarlatılmış iki çubuk. 16 piksele küçültülünce çubuklar 2 piksel kalıyor,
// ince ama net görünüyor.
const iconPlus = (x, y) =>
  insideRounded(x, y, 7, 14, 25, 18, 2) || insideRounded(x, y, 14, 7, 18, 25, 2);

// Arkadaş ikonu (sosyal buton): önde bir, arkada sağda bir kişi silueti. Öndeki kişinin
// biraz genişletilmiş hali arkadakinden çıkarılıyor; iki kişi arasında ince bir boşluk kalıyor
// ve ikon tek renkte de iki ayrı kişi olarak okunuyor.
const frontPerson = (x, y, grow) =>
  insideCircle(x, y, 12, 11, 5.5 + grow) || insideRounded(x, y, 3 - grow, 19 - grow, 21 + grow, 30 + grow, 7 + grow);
const backPerson = (x, y) => insideCircle(x, y, 22, 9, 4.5) || insideRounded(x, y, 16, 16, 29, 26, 6);
const iconFriends = (x, y) => frontPerson(x, y, 0) || (backPerson(x, y) && !frontPerson(x, y, 2));

// Göz ikonları (chat'i gizle / göster butonu). Göz kapağı, üst üste binen iki dairenin kesişimi
// olan badem şekli; içi boş bir çerçeve ve ortada dolu bir göz bebeği.
const EYE_OFFSET = 10;
const EYE_RADIUS = 17;
const insideLens = (x, y, grow) =>
  insideCircle(x, y, 16, 16 + EYE_OFFSET, EYE_RADIUS + grow) && insideCircle(x, y, 16, 16 - EYE_OFFSET, EYE_RADIUS + grow);
const iconEye = (x, y) => (insideLens(x, y, 0) && !insideLens(x, y, -2.4)) || insideCircle(x, y, 16, 16, 4.5);

// Çapraz çizgi (göz kapalı): sol alttan sağ üste. Çizginin iki yanında boşluk bırakılıyor ki
// çizgi gözün üstünde net okunsun.
function distanceToSegment(x, y, ax, ay, bx, by) {
  const dx = bx - ax, dy = by - ay;
  const t = Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)));
  const px = ax + t * dx - x, py = ay + t * dy - y;
  return Math.sqrt(px * px + py * py);
}
const slashDistance = (x, y) => distanceToSegment(x, y, 5, 27, 27, 5);
const iconEyeOff = (x, y) => (iconEye(x, y) && slashDistance(x, y) > 3.4) || slashDistance(x, y) <= 1.5;


// Mektup ikonları (Letters.lua, fısıltı mektupları). Kapalı zarf: yuvarlak köşeli gövde, kapak
// çizgisi delik olarak bırakıldı ki tek renkte de "zarf" diye okunsun. Açık zarf (konuşma
// penceresi açıkken): ağzı V şeklinde açık cep ve içinden çıkan, iki satır yazılı kâğıt; kâğıtla
// cebin arasında ince bir boşluk var.
const letterBody = (x, y) => insideRounded(x, y, 2, 6, 30, 26, 3.5);
const letterFlap = (x, y) =>
  Math.min(distanceToSegment(x, y, 3.5, 8.5, 16, 18.5), distanceToSegment(x, y, 28.5, 8.5, 16, 18.5)) <= 1.2;
const iconLetter = (x, y) => letterBody(x, y) && !letterFlap(x, y);

const OPEN_MOUTH = [[2, 11.5], [30, 11.5], [16, 22]];
const openPocket = (x, y) => insideRounded(x, y, 2, 12, 30, 29, 3.5) && !insideTriangle(x, y, ...OPEN_MOUTH);
const openEdge = (x, y) =>
  Math.min(distanceToSegment(x, y, 2, 11.5, 16, 22), distanceToSegment(x, y, 30, 11.5, 16, 22));
const openLines = (x, y) => insideRounded(x, y, 10.5, 6.5, 21.5, 8.5, 1) || insideRounded(x, y, 10.5, 11, 21.5, 13, 1);
const openPaper = (x, y) =>
  insideRounded(x, y, 7, 2.5, 25, 24, 1.8) &&
  (y < 12 || insideTriangle(x, y, ...OPEN_MOUTH)) &&
  openEdge(x, y) > 1.3 &&
  !openLines(x, y);
const iconLetterOpen = (x, y) => openPocket(x, y) || openPaper(x, y);

function writeTGA(file, shape) {
  const header = Buffer.alloc(18);
  header[2] = 2; // sıkıştırılmamış, gerçek renk
  header.writeUInt16LE(SIZE, 12);
  header.writeUInt16LE(SIZE, 14);
  header[16] = 32; // piksel başına 32 bit
  header[17] = 0x08; // 8 bit saydamlık, sol alttan başlayan satırlar
  const pixels = Buffer.alloc(SIZE * SIZE * 4);
  let i = 0;
  for (let row = SIZE - 1; row >= 0; row--) {
    for (let col = 0; col < SIZE; col++) {
      const alpha = Math.round(coverage(col, row, shape) * 255);
      pixels[i++] = 255; // B
      pixels[i++] = 255; // G
      pixels[i++] = 255; // R
      pixels[i++] = alpha;
    }
  }
  fs.writeFileSync(path.join(OUT_DIR, file), Buffer.concat([header, pixels]));

  // Intent: Oyunu açmadan şeklin doğru çıktığını görebilmek için kaba bir yazı önizlemesi.
  let preview = "";
  for (let row = 0; row < SIZE; row += 2) {
    let line = "";
    for (let col = 0; col < SIZE; col++) {
      const a = coverage(col, row, shape);
      line += a > 0.75 ? "#" : a > 0.25 ? "+" : a > 0 ? "." : " ";
    }
    preview += line + "\n";
  }
  console.log(file + "\n" + preview);
}

fs.mkdirSync(OUT_DIR, { recursive: true });
writeTGA("TabFill.tga", tabFill);
writeTGA("TabBorder.tga", tabBorder);
writeTGA("IconChat.tga", iconChat);
writeTGA("IconPlus.tga", iconPlus);
writeTGA("CapsuleFill.tga", capsuleFill);
writeTGA("CapsuleBorder.tga", capsuleBorder);
writeTGA("IconFriends.tga", iconFriends);
writeTGA("IconEye.tga", iconEye);
writeTGA("IconEyeOff.tga", iconEyeOff);
writeTGA("IconLetter.tga", iconLetter);
writeTGA("IconLetterOpen.tga", iconLetterOpen);
