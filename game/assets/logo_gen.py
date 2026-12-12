#!/usr/bin/env python3
"""Generates the ONE MORE DAY brand logo (badge + banner) with Pillow.

Run:  python assets/logo_gen.py   ->  assets/logo.png (1024x1024 badge)
                                     assets/logo_banner.png (1800x560 lockup)
Design: gold sunrise over a navy skyline inside a ringed navy badge,
amber wordmark, letterspaced tagline. Matches the game's palette
(gold #F5C33B-ish, navy panels, candy saturation).
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
NAVY = (13, 22, 44)
NAVY2 = (22, 36, 68)
GOLD = (245, 195, 59)
GOLD_D = (214, 154, 32)
CREAM = (252, 240, 214)
SKYLINE = (10, 16, 30)


def font(size, kind="arial"):
    """kind='impact' -> heavy condensed display face (the wordmark); else Arial Bold."""
    candidates = (
        (r"C:\Windows\Fonts\impact.ttf", r"C:\Windows\Fonts\IMPACT.TTF")
        if kind == "impact"
        else (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\ARIALBD.TTF")
    )
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    for path in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeuib.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def spaced_text(draw, xy, text, fnt, fill, tracking, stroke_width=0, stroke_fill=None):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=fnt, fill=fill, stroke_width=stroke_width,
                  stroke_fill=stroke_fill if stroke_fill is not None else fill)
        x += draw.textlength(ch, font=fnt) + tracking
    return x


def text_w(draw, text, fnt, tracking):
    return sum(draw.textlength(ch, font=fnt) for ch in text) + tracking * max(0, len(text) - 1)


def skyline(draw, base_y, cx, span, heights, col):
    x = cx - span / 2
    w = span / len(heights)
    for i, hh in enumerate(heights):
        x0 = x + i * w + 2
        x1 = x + (i + 1) * w - 2
        draw.rectangle([x0, base_y - hh, x1, base_y], fill=col)
        # lit windows
        rows = max(1, int(hh // 34))
        cols = max(1, int((x1 - x0) // 26))
        for r in range(rows):
            for c in range(cols):
                if (r * 7 + c * 3 + i) % 3 == 0:
                    wx = x0 + 8 + c * 24
                    wy = base_y - hh + 10 + r * 30
                    draw.rectangle([wx, wy, wx + 7, wy + 10], fill=(255, 214, 120))


def badge(size=1024):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2
    r_out = size * 0.48
    # soft outer glow ring
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], outline=GOLD + (110,), width=10)
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(img)
    # badge body
    d.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], fill=NAVY + (255,))
    d.ellipse([c - r_out + 26, c - r_out + 26, c + r_out - 26, c + r_out - 26], outline=GOLD + (255,), width=8)

    clip = Image.new("L", (size, size), 0)
    cd = ImageDraw.Draw(clip)
    cd.ellipse([c - r_out + 34, c - r_out + 34, c + r_out - 34, c + r_out - 34], fill=255)
    inner = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    idr = ImageDraw.Draw(inner)
    horizon = c + r_out * 0.42
    # sky gradient bands
    for i in range(40):
        t = i / 40.0
        y0 = c - r_out + 34 + (horizon - (c - r_out + 34)) * t
        col = tuple(int(NAVY2[k] + (86 - NAVY2[k]) * t) for k in range(3)) if t < 0.8 else (250, 196, 110)
        idr.rectangle([0, y0, size, y0 + size / 40 + 2], fill=col + (255,))
    # sun: semicircle + rays
    sun_r = r_out * 0.34
    sun_cy = horizon
    for a in range(0, 180, 15):
        ang = math.radians(a)
        x0 = c + math.cos(ang) * sun_r * 1.18
        y0 = sun_cy - math.sin(ang) * sun_r * 1.18
        x1 = c + math.cos(ang) * sun_r * 1.45
        y1 = sun_cy - math.sin(ang) * sun_r * 1.45
        idr.line([x0, y0, x1, y1], fill=GOLD + (255,), width=12)
    idr.ellipse([c - sun_r, sun_cy - sun_r, c + sun_r, sun_cy + sun_r], fill=GOLD + (255,))
    idr.ellipse([c - sun_r * 0.82, sun_cy - sun_r * 0.82, c + sun_r * 0.82, sun_cy + sun_r * 0.82], fill=GOLD_D + (255,))
    idr.ellipse([c - sun_r * 0.62, sun_cy - sun_r * 0.6, c + sun_r * 0.62, sun_cy + sun_r * 0.62], fill=(255, 222, 140, 255))
    # skyline over the sun's lower half
    skyline(idr, horizon + 6, c, r_out * 1.55, [120, 210, 150, 280, 190, 320, 170, 240, 130], SKYLINE + (255,))
    idr.rectangle([0, horizon + 6, size, size], fill=NAVY + (255,))
    skyline(idr, horizon + 6, c, r_out * 1.55, [120, 210, 150, 280, 190, 320, 170, 240, 130], SKYLINE + (255,))
    # coin dots drifting up
    for (dx, dy, rr) in [(-0.62, -0.5, 26), (0.66, -0.62, 32), (-0.8, -0.2, 20), (0.82, -0.3, 22), (0.0, -0.86, 24)]:
        x, y = c + dx * r_out, c + dy * r_out
        idr.ellipse([x - rr, y - rr, x + rr, y + rr], fill=GOLD + (240,), outline=GOLD_D + (255,), width=5)
        idr.text((x - rr * 0.32, y - rr * 0.5), "$", font=font(int(rr * 1.1)), fill=NAVY + (255,))
    img.paste(inner, (0, 0), clip)
    return img


def banner():
    W, H = 1800, 560
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    b = badge(520)
    img.alpha_composite(b, (20, 20))
    d = ImageDraw.Draw(img)
    tx = 600
    right_edge = W - 48  # hard margin: text must never cross this (Y was clipped before)
    # IMPACT wordmark (heavy condensed display face): tight tracking, gold
    # gradient-ish treatment via layered fills, dark outline + soft shadow for
    # the effortlessly-polished look. Auto-fit so it NEVER clips again.
    title = "ONE MORE DAY"
    tracking = 2
    size = 212
    f_title = font(size, "impact")
    while text_w(d, title, f_title, tracking) > right_edge - tx - 16 and size > 40:
        size -= 6
        f_title = font(size, "impact")
    tw = text_w(d, title, f_title, tracking)
    assert tx + tw <= right_edge, f"title {tx + tw} exceeds {right_edge}"
    ty = 118
    # soft drop shadow
    spaced_text(d, (tx + 6, ty + 8), title, f_title, (0, 0, 0, 140), tracking)
    # outline pass (dark navy stroke) then gold face, then a bright top sheen row
    spaced_text(d, (tx, ty), title, f_title, GOLD + (255,), tracking, stroke_width=3, stroke_fill=NAVY + (255,))
    sheen = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    spaced_text(sd, (tx, ty), title, f_title, (255, 240, 190, 255), tracking)
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    md.rectangle([0, 0, W, ty + size // 2], fill=255)  # top half = sheen
    img.paste(sheen, (0, 0), mask)
    d = ImageDraw.Draw(img)
    # gold accent rule under the wordmark, exactly title-width
    rule_y = ty + size + 22
    d.rectangle([tx, rule_y, tx + tw - 2, rule_y + 7], fill=GOLD + (255,))
    # Tagline (Impact, smaller) fitted to the SAME width — lockup alignment.
    tag = "ONE SMALL STEP · EVERY DAY"
    tsize = 52
    f_tag = font(tsize, "impact")
    while text_w(d, tag, f_tag, tracking) > tw - 4 and tsize > 14:
        tsize -= 2
        f_tag = font(tsize, "impact")
    spaced_text(d, (tx + 2, rule_y + 22), tag, f_tag, CREAM + (255,), tracking, stroke_width=2, stroke_fill=NAVY + (255,))
    f_sub = font(30)
    d.text((tx + 4, rule_y + 22 + tsize + 12), "A little life, leveled up.", font=f_sub, fill=(168, 188, 216, 255))
    return img


if __name__ == "__main__":
    badge(1024).save(os.path.join(HERE, "logo.png"))
    banner().save(os.path.join(HERE, "logo_banner.png"))
    print("wrote", os.path.join(HERE, "logo.png"), os.path.join(HERE, "logo_banner.png"))
