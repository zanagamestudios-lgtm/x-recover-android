"""Draws the sample Android home screen used by demo mode: python make_phone.py en|tr|ku."""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 720, 1600
LANG = sys.argv[1] if len(sys.argv) > 1 else "en"
TEXT = {
    "en": ("Monday, December 14", ["Phone", "Messages", "Camera", "Gallery", "Music", "Weather",
                                   "Notes", "Calendar", "Clock", "Health", "Files", "Settings"]),
    "tr": ("Pazartesi, 14 Aralık", ["Telefon", "Mesaj", "Kamera", "Galeri", "Müzik", "Hava",
                                    "Notlar", "Takvim", "Saat", "Sağlık", "Dosya", "Ayarlar"]),
    "ku": ("Duşem, 14 Berfanbar", ["Telefon", "Peyam", "Kamera", "Galerî", "Muzîk", "Hewa",
                                   "Not", "Salname", "Saet", "Tendurist", "Pel", "Mîheng"]),
}
DATE, LABELS = TEXT[LANG]
out = Path(__file__).with_name(f"phone-{LANG}.png")

img = Image.new("RGB", (W, H))
px = img.load()
for y in range(H):
    for x in range(W):
        t = y / H
        u = x / W
        r = int(20 + 60 * t + 30 * u)
        g = int(40 + 30 * math.sin(t * 3.1) + 20 * u)
        b = int(110 + 90 * (1 - t))
        px[x, y] = (r, g, min(b, 255))
# soft blobs
blob = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(blob)
d.ellipse((-200, 200, 500, 900), fill=(255, 120, 90, 110))
d.ellipse((300, 700, 1000, 1400), fill=(90, 200, 255, 90))
blob = blob.filter(ImageFilter.GaussianBlur(120))
img = Image.alpha_composite(img.convert("RGBA"), blob)

def font(size, bold=False):
    name = "segoeuib.ttf" if bold else "segoeui.ttf"
    try:
        return ImageFont.truetype(f"C:/Windows/Fonts/{name}", size)
    except OSError:
        return ImageFont.load_default()

d = ImageDraw.Draw(img)
white = (255, 255, 255, 255)
d.text((36, 18), "09:41", font=font(30, True), fill=white)
d.text((W - 150, 18), "5G  82%", font=font(28, True), fill=white)
d.text((W // 2, 250), "09:41", font=font(170), fill=white, anchor="mm")
d.text((W // 2, 360), DATE, font=font(40), fill=white, anchor="mm")

colors = [(52, 199, 89), (0, 122, 255), (255, 149, 0), (255, 59, 48),
          (175, 82, 222), (90, 200, 250), (255, 204, 0), (88, 86, 214),
          (48, 176, 199), (255, 45, 85), (162, 132, 94), (99, 99, 102)]
labels = LABELS
glyphs = ["☎", "✉", "◉", "▣", "♪", "☁", "✎", "▦", "◷", "♥", "▤", "⚙"]
gf = ImageFont.truetype("C:/Windows/Fonts/seguisym.ttf", 64)
size, gap = 128, 44
x0 = (W - (4 * size + 3 * gap)) // 2
for i, (c, lab, gl) in enumerate(zip(colors, labels, glyphs)):
    r, col = divmod(i, 4)
    x = x0 + col * (size + gap)
    y = 640 + r * (size + 92)
    d.rounded_rectangle((x, y, x + size, y + size), radius=34, fill=c + (255,))
    d.text((x + size / 2, y + size / 2), gl, font=gf, fill=white, anchor="mm")
    d.text((x + size / 2, y + size + 30), lab, font=font(26), fill=white, anchor="mm")

# dock (translucent)
dock = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(dock).rounded_rectangle((40, H - 250, W - 40, H - 90), radius=56, fill=(255, 255, 255, 55))
img = Image.alpha_composite(img, dock)
d = ImageDraw.Draw(img)
for i in range(4):
    x = x0 + i * (size + gap)
    d.rounded_rectangle((x, H - 234, x + size, H - 106), radius=34, fill=colors[[0, 1, 5, 3][i]] + (255,))
    d.text((x + size / 2, H - 170), glyphs[[0, 1, 5, 3][i]], font=gf, fill=white, anchor="mm")
d.rounded_rectangle((W // 2 - 90, H - 40, W // 2 + 90, H - 30), radius=5, fill=white)

img.convert("RGB").save(out, optimize=True)
print(out, out.stat().st_size)
