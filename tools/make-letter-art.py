"""Fısıltı mektuplarının zarf resimleri (Media/Letter*.tga). Kullanım: python tools/make-letter-art.py

Intent (oyuncu, 2026-12-07: "mektup ikonu ve mektup animasyonu işi için higgsfielddan
faydalanalım"): zarfın resmi ve iki animasyonu Higgsfield ile üretildi (model gpt_image_2_6,
GIF, 8 kare, 288x288, saydam zemin). Kaynaklar tools/art altında:
  letter_open_source.gif    kapalı zarftan açık zarfa: kapak mühürle birlikte kalkar, mektup çıkar
  letter_arrive_source.gif  gelen zarf: eğik gelir, sallanır, konarken basılıp esner, mühürde parıltı
İkincisi birincinin kapalı karesi örnek verilerek üretildi (aynı zarf). Üretilen görsel olduğu
gibi kullanılmıyor; bu betik oyuna giden dokuları kaynaktan her seferinde yeniden kurar:
  1. Hizalama: gelme animasyonunun son karesindeki (duran) zarf, açılma animasyonunun ilk
     karesindeki (kapalı) zarfla aynı kutuya oturtulur; iki sayfa arasında geçerken zarf oynamasın.
  2. Ortak kesim: bütün karelerin kapladığı alan kare olarak kesilir (hepsinde aynı kesim: zarf
     kareden kareye yerinde kalır), 128'lik kareye küçültülür. Küçültme önce renkler alfa ile
     çarpılarak yapılır: GIF'in saydam piksellerinin rengi kenarlara sızmaz.
  3. Mührün rengi: kaynakta kırmızı. Sohbetin renkleriyle iki sürüm çıkar: fısıltı pembe,
     Battle.net fısıltısı camgöbeği (oyunun sohbet renkleri; eski tek renkli ikon da böyle
     boyanıyordu). Kırmızı pikseller renk tonundan tanınır (ton 0-11 derece; kahverengi çizgi
     15-25, altın kenar 30-45 derecede), sadece tonları kaydırılır, ışık gölge aynı kalır.
  4. Sayfa: 4 sütun x 2 satır, 512x256, sıkıştırılmamış 32 bit TGA (make-media.js ile aynı
     biçim: satırlar sol alt köşeden). Kare sırası soldan sağa, üstten alta (Letters.lua
     FrameCoords).
Çıktı: Media/LetterOpenW.tga, LetterOpenB.tga, LetterArriveW.tga, LetterArriveB.tga ve betiğin
yazdırdığı ölçüler (zarfın kare içindeki yeri; Letters.lua'daki ART_BODY sayıları bunlar).
"""
import colorsys
import os
import struct
import sys

from PIL import Image, ImageSequence

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "art")
OUT = os.path.join(HERE, "..", "Media")

FRAME = 128           # bir karenin oyundaki dokusu
COLUMNS, ROWS = 4, 2  # Letters.lua ART_COLUMNS / ART_ROWS
PAD = 4               # ortak kesimin çevresindeki pay (kaynak pikseli)
# Mührün tonu (derece). Kaynakta 0-11 arası kırmızı; hedefler oyunun sohbet renklerinin tonu.
SEAL_HUE_MAX = 11
SEAL_HUE_MIN = 345
SEAL_TARGETS = {"W": 312, "B": 186}


def frames_of(name):
    image = Image.open(os.path.join(ART, name))
    frames = [frame.convert("RGBA") for frame in ImageSequence.Iterator(image)]
    assert len(frames) == COLUMNS * ROWS, (name, len(frames))
    return frames


def bbox(frame):
    return frame.getchannel("A").getbbox()


def fit(frame, src, dst):
    """Kareyi, src kutusu dst kutusuna oturacak şekilde ölçekleyip kaydırır (aynı tuvalde)."""
    sx = (dst[2] - dst[0]) / (src[2] - src[0])
    sy = (dst[3] - dst[1]) / (src[3] - src[1])
    # PIL'in afin dönüşümü çıktı pikselinden kaynak pikseline gider.
    matrix = (1 / sx, 0, src[0] - dst[0] / sx, 0, 1 / sy, src[1] - dst[1] / sy)
    premultiplied = frame.convert("RGBa").transform(frame.size, Image.AFFINE, matrix, resample=Image.BICUBIC)
    return premultiplied.convert("RGBA")


def recolor(frame, target_hue):
    out = frame.copy()
    pixels = out.load()
    width, height = out.size
    for y in range(height):
        for x in range(width):
            r, g, b, a = pixels[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            degrees = h * 360.0
            if (degrees <= SEAL_HUE_MAX or degrees >= SEAL_HUE_MIN) and s > 0.25 and v > 0.15:
                # Tonun kırmızıdan uzaklığı korunur: mührün içindeki ton oyunu kaybolmasın.
                offset = degrees if degrees <= 180 else degrees - 360
                nr, ng, nb = colorsys.hsv_to_rgb(((target_hue + offset) % 360) / 360.0, s, v)
                pixels[x, y] = (int(nr * 255 + 0.5), int(ng * 255 + 0.5), int(nb * 255 + 0.5), a)
    return out


def shrink(frame, box):
    canvas = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), (0, 0, 0, 0))
    canvas.paste(frame, (-box[0], -box[1]))
    return canvas.convert("RGBa").resize((FRAME, FRAME), Image.LANCZOS).convert("RGBA")


def sheet(frames):
    out = Image.new("RGBA", (FRAME * COLUMNS, FRAME * ROWS), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        out.paste(frame, ((index % COLUMNS) * FRAME, (index // COLUMNS) * FRAME))
    return out


def write_tga(path, image):
    """Sıkıştırılmamış 32 bit TGA, satırlar sol alt köşeden, BGRA (oyunun okuduğu biçim)."""
    width, height = image.size
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8)
    r, g, b, a = image.split()
    flipped = Image.merge("RGBA", (b, g, r, a)).transpose(Image.FLIP_TOP_BOTTOM)
    with open(path, "wb") as handle:
        handle.write(header)
        handle.write(flipped.tobytes())


def main():
    opening = frames_of("letter_open_source.gif")
    arriving = frames_of("letter_arrive_source.gif")
    rest = bbox(opening[0])
    landed = bbox(arriving[-1])
    arriving = [fit(frame, landed, rest) for frame in arriving]

    boxes = [bbox(frame) for frame in opening + arriving]
    left, top = min(b[0] for b in boxes), min(b[1] for b in boxes)
    right, bottom = max(b[2] for b in boxes), max(b[3] for b in boxes)
    side = max(right - left, bottom - top) + 2 * PAD
    cx, cy = (left + right) / 2.0, (top + bottom) / 2.0
    box = (int(round(cx - side / 2.0)), int(round(cy - side / 2.0)))
    box = (box[0], box[1], box[0] + side, box[1] + side)

    written = []
    for suffix, hue in sorted(SEAL_TARGETS.items()):
        for name, frames in (("LetterOpen", opening), ("LetterArrive", arriving)):
            small = [shrink(recolor(frame, hue), box) for frame in frames]
            path = os.path.join(OUT, name + suffix + ".tga")
            write_tga(path, sheet(small))
            written.append((name + suffix, small))
            print("%s.tga  %dx%d" % (name + suffix, FRAME * COLUMNS, FRAME * ROWS))

    # Kapalı zarfın kare içindeki yeri (0-1): Letters.lua ikonun, rozetin ve ışığın yerini bundan hesaplar.
    body = [(rest[0] - box[0]) / side, (rest[1] - box[1]) / side, (rest[2] - box[0]) / side, (rest[3] - box[1]) / side]
    print("ortak kesim: %s, kenar %d kaynak pikseli" % (box, side))
    print("kapalı zarf (sol, üst, sağ, alt; karenin oranı): %.3f %.3f %.3f %.3f" % tuple(body))

    # İsteğe bağlı önizleme: python tools/make-letter-art.py <dosya.png> (koyu zeminde, 1x ve küçük).
    if len(sys.argv) > 1:
        preview = Image.new("RGBA", (FRAME * 8, (FRAME + 56) * len(written)), (40, 44, 52, 255))
        for row, (_, small) in enumerate(written):
            for index, frame in enumerate(small):
                preview.alpha_composite(frame, (index * FRAME, row * (FRAME + 56)))
                tiny = frame.convert("RGBa").resize((40, 40), Image.LANCZOS).convert("RGBA")
                preview.alpha_composite(tiny, (index * FRAME + 44, row * (FRAME + 56) + FRAME + 8))
        preview.save(sys.argv[1])


if __name__ == "__main__":
    main()
