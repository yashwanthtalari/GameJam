#!/usr/bin/env python3
"""Generates the rune stone's engraved face texture: weathered dark granite
with glowing Impact text "ONE MORE DAY" + a small sun glyph above it.
Run -> assets/rune_face.png (1024x1024). Used as the stone face's albedo AND
emission map in-game (the text glows, the stone stays dark).
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
random.seed(90210)

W = H = 1024
BASE = (52, 54, 60)
DARK = (34, 35, 40)
LIGHT = (88, 90, 96)


def impact(size):
    p = r"C:\Windows\Fonts\impact.ttf"
    if os.path.exists(p):
        return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def granite():
    img = Image.new("RGB", (W, H), BASE)
    d = ImageDraw.Draw(img)
    # mottled patches
    for _ in range(2600):
        x, y = random.randrange(W), random.randrange(H)
        r = random.randrange(3, 26)
        col = random.choice([DARK, LIGHT, (64, 66, 72), (44, 45, 50)])
        d.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill=col)
    # speckle grain
    for _ in range(14000):
        x, y = random.randrange(W), random.randrange(H)
        v = random.randrange(-26, 30)
        px = img.getpixel((x, y))
        img.putpixel((x, y), tuple(max(0, min(255, c + v)) for c in px))
    # cracks: jagged polylines
    for _ in range(9):
        x, y = random.randrange(W), random.randrange(H)
        pts = [(x, y)]
        for _ in range(random.randrange(5, 11)):
            x += random.randrange(-40, 41)
            y += random.randrange(10, 55)
            pts.append((x, y))
        d.line(pts, fill=(22, 22, 26), width=3)
        d.line([(px + 2, py + 2) for px, py in pts], fill=(96, 98, 104), width=1)
    # worn edge vignette
    vig = Image.new("L", (W, H), 0)
    vd = ImageDraw.Draw(vig)
    vd.ellipse([-220, -260, W + 220, H + 260], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(90))
    dark_img = Image.new("RGB", (W, H), (18, 18, 21))
    img = Image.composite(img, dark_img, vig)
    return img


def sun_glyph(d, cx, cy, r):
    gold = (255, 196, 64)
    for a in range(0, 360, 30):
        ang = math.radians(a)
        x0 = cx + math.cos(ang) * r * 1.25
        y0 = cy + math.sin(ang) * r * 1.25
        x1 = cx + math.cos(ang) * r * 1.62
        y1 = cy + math.sin(ang) * r * 1.62
        d.line([x0, y0, x1, y1], fill=gold, width=7)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=gold)
    d.ellipse([cx - r * 0.7, cy - r * 0.7, cx + r * 0.7, cy + r * 0.7], fill=(255, 224, 130))


def face():
    img = granite()
    d = ImageDraw.Draw(img)
    cx, cy = W // 2, 300
    sun_glyph(d, cx, cy, 74)
    # engraved divider rune row
    for i, dx in enumerate(range(-240, 241, 60)):
        if i % 2 == 0:
            d.line([cx + dx, 452, cx + dx + 16, 492], fill=(255, 196, 64), width=6)
        else:
            d.text((cx + dx - 8, 444), "•", font=impact(34), fill=(255, 196, 64))
    # THE WORDS — Impact, huge, gold with dark engraved edge
    text = "ONE MORE DAY"
    size = 150
    f = impact(size)
    while d.textlength(text, font=f) > W - 140 and size > 40:
        size -= 4
        f = impact(size)
    tw = d.textlength(text, font=f)
    tx, ty = (W - tw) / 2, 520
    # engraved shadow (carved depth), then glowing face
    d.text((tx + 4, ty + 5), text, font=f, fill=(16, 16, 20))
    d.text((tx, ty), text, font=f, fill=(255, 196, 64), stroke_width=2, stroke_fill=(120, 84, 20))
    # bottom micro-runes
    d.text((W // 2 - 130, 880), "★  ★  ★", font=impact(40), fill=(200, 170, 90))
    return img


def glow_version(src):
    """Emission companion: black everywhere except the gold glyphs (bright)."""
    out = Image.new("RGB", (W, H), (0, 0, 0))
    px = src.load()
    opx = out.load()
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y]
            warmth = r - b  # gold pixels are warm-dominant
            if warmth > 60 and r > 150:
                opx[x, y] = (255, 190, 60)
    return out.filter(ImageFilter.GaussianBlur(1.2))


if __name__ == "__main__":
    f = face()
    f.save(os.path.join(HERE, "rune_face.png"))
    glow_version(f).save(os.path.join(HERE, "rune_face_glow.png"))
    print("wrote rune_face.png + rune_face_glow.png")
