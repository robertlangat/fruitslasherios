#!/usr/bin/env python3
"""Generates every original art and audio asset for FruitSlasher (iOS).

All images and sounds are synthesized by this script (no stock art, samples or third-party
game assets). The only external asset is the Archivo Black font (SIL OFL 1.1).

Usage: python3 tools/generate_assets.py        (needs numpy, Pillow, ffmpeg)
"""
import json
import math
import os
import random
import subprocess
import wave

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, "FruitSlasher")
XC = os.path.join(APP, "Assets.xcassets")
ATLAS = os.path.join(APP, "Resources", "Sprites.atlas")
SOUNDS = os.path.join(APP, "Resources", "Sounds")
FONT = os.path.join(APP, "Resources", "Fonts", "ArchivoBlack-Regular.ttf")
DOCS = os.path.join(ROOT, "docs")

INK = (24, 14, 30)
CREAM = (255, 244, 224)
LIME = (182, 242, 74)
MANGO = (255, 138, 31)
MAGENTA = (255, 61, 127)

K = 2           # supersampling
SPR = 320       # sprite canvas (px, final)
R = 108         # base fruit radius (px, final)

rnd = random.Random(42)


# =========================================================================== helpers

def canvas(size=SPR):
    return Image.new("RGBA", (size * K, size * K), (0, 0, 0, 0))


def finish(img, size=SPR):
    return img.resize((size, size), Image.LANCZOS)


def mask_from(draw_fn, size=SPR):
    m = Image.new("L", (size * K, size * K), 0)
    draw_fn(ImageDraw.Draw(m), 255)
    return m


def fill_mask(img, mask, color):
    layer = Image.new("RGBA", img.size, color + (255,) if len(color) == 3 else color)
    img.paste(layer, (0, 0), mask)


def outline(img, mask, width=7):
    grown = mask.filter(ImageFilter.MaxFilter(width * 2 + 1 if width * 2 + 1 <= 15 else 15))
    if width * 2 + 1 > 15:
        for _ in range((width * 2) // 14):
            grown = grown.filter(ImageFilter.MaxFilter(15))
    ink = Image.new("RGBA", img.size, INK + (255,))
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    base.paste(ink, (0, 0), grown)
    base.alpha_composite(img)
    return base


def shade(img, mask, light=(0.35, 0.3), strength=0.55):
    """Adds a soft 3D look: dark lower-right, bright highlight upper-left, clipped to mask."""
    w, h = img.size
    m = np.array(mask, dtype=np.float32) / 255.0
    ys, xs = np.nonzero(m > 0.5)
    if len(xs) == 0:
        return img
    cx, cy = xs.mean(), ys.mean()
    rx, ry = (xs.max() - xs.min()) / 2 + 1, (ys.max() - ys.min()) / 2 + 1
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    nx, ny = (x - cx) / rx, (y - cy) / ry
    d = np.sqrt(nx ** 2 + ny ** 2)
    dark = np.clip((nx * 0.5 + ny * 0.7 + 0.15), 0, 1) * strength * np.clip(d, 0, 1) ** 0.8
    hl = np.exp(-(((nx + light[0]) ** 2) / 0.05 + ((ny + light[1]) ** 2) / 0.03)) * 0.55
    arr = np.array(img, dtype=np.float32)
    rgb = arr[:, :, :3]
    rgb = rgb * (1 - dark[:, :, None] * m[:, :, None])
    rgb = rgb + (255 - rgb) * (hl[:, :, None] * m[:, :, None])
    arr[:, :, :3] = np.clip(rgb, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def speckle(img, mask, color, count, size, seed=1):
    r = random.Random(seed)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w, h = img.size
    for _ in range(count):
        x, y = r.uniform(0, w), r.uniform(0, h)
        s = size * r.uniform(0.6, 1.3)
        d.ellipse((x - s, y - s * 1.2, x + s, y + s * 1.2), fill=color)
    clipped = Image.new("RGBA", img.size, (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), ImageChops.multiply(mask, layer.getchannel("A")))
    img.alpha_composite(clipped)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


# =========================================================================== fruit shapes
# Each shape function draws the silhouette into `d` with `fill`, centred in the canvas.

C = SPR * K / 2
RR = R * K


def ell(d, fill, rx, ry, cx=C, cy=C):
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=fill)


def shape_round(sx=1.0, sy=1.0):
    return lambda d, f: ell(d, f, RR * sx, RR * sy)


def shape_banana(d, f):
    pts = []
    n = 40
    for i in range(n + 1):  # outer arc
        a = math.radians(200 + 140 * i / n)
        pts.append((C + math.cos(a) * RR * 1.25, C + 0.15 * RR + math.sin(a) * RR * 1.0))
    for i in range(n, -1, -1):  # inner arc
        a = math.radians(205 + 130 * i / n)
        pts.append((C + math.cos(a) * RR * 1.0, C + 0.55 * RR + math.sin(a) * RR * 0.8))
    d.polygon(pts, fill=f)


def shape_pear(d, f):
    ell(d, f, RR * 0.88, RR * 0.82, C, C + RR * 0.25)
    ell(d, f, RR * 0.58, RR * 0.6, C, C - RR * 0.38)


def shape_strawberry(d, f):
    pts = []
    for i in range(60):
        t = i / 60 * 2 * math.pi
        x = math.sin(t) ** 3 * 0.0 + math.sin(t)
        r = 1.0 - 0.35 * max(0, math.cos(t)) ** 2
        pts.append((C + math.sin(t) * RR * 0.95 * (0.65 + 0.35 * (1 - (1 + math.cos(t)) / 2)) ,
                    C + RR * 0.05 - math.cos(t) * RR * 1.0))
    # heart-ish cone: wide top, pointy bottom
    pts = []
    for i in range(80):
        t = i / 80 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((C + x / 16 * RR * 0.95, C - y / 16 * RR * 1.05 + RR * 0.1))
    d.polygon(pts, fill=f)


def shape_grapes(d, f):
    for (dx, dy, r) in GRAPE_BALLS:
        ell(d, f, RR * r, RR * r, C + dx * RR, C + dy * RR)


GRAPE_BALLS = [(-0.45, -0.45, 0.3), (0.0, -0.5, 0.3), (0.45, -0.45, 0.3), (-0.25, -0.05, 0.3), (0.25, -0.05, 0.3),
               (-0.62, -0.05, 0.27), (0.62, -0.05, 0.27), (0.0, 0.35, 0.3), (-0.38, 0.35, 0.27), (0.38, 0.35, 0.27),
               (0.0, 0.75, 0.27), (-0.2, 0.62, 0.25), (0.2, 0.62, 0.25)]


def shape_lemon(d, f):
    ell(d, f, RR * 0.95, RR * 0.72)
    d.polygon([(C - RR * 1.15, C), (C - RR * 0.8, C - RR * 0.25), (C - RR * 0.8, C + RR * 0.25)], fill=f)
    d.polygon([(C + RR * 1.15, C), (C + RR * 0.8, C - RR * 0.25), (C + RR * 0.8, C + RR * 0.25)], fill=f)


FRUITS = {
    # name: skin, skin2, flesh, pith, juice, shape, skin pattern, cut pattern
    "watermelon": dict(skin=(34, 120, 46), skin2=(130, 200, 85), flesh=(238, 50, 64), pith=(236, 248, 206), juice=(240, 50, 70),
                       shape=shape_round(1.2, 0.98), pat="stripes", cut="seeds", rind=0.12),
    "pineapple": dict(skin=(222, 158, 42), skin2=(120, 82, 22), flesh=(255, 226, 82), pith=(240, 196, 64), juice=(255, 228, 80),
                      shape=shape_round(0.82, 1.08), pat="diamond", cut="core", crown=True),
    "orange": dict(skin=(255, 142, 22), skin2=(226, 108, 10), flesh=(255, 176, 48), pith=(255, 236, 196), juice=(255, 150, 25),
                   shape=shape_round(1, 0.97), pat="dimples", cut="segments", leaf=True),
    "banana": dict(skin=(255, 222, 52), skin2=(130, 92, 32), flesh=(255, 248, 214), pith=(255, 236, 130), juice=(255, 245, 200),
                   shape=shape_banana, pat="banana", cut="plain"),
    "coconut": dict(skin=(112, 70, 36), skin2=(70, 42, 20), flesh=(250, 248, 240), pith=(122, 80, 42), juice=(240, 240, 235),
                    shape=shape_round(1, 1.02), pat="fibre", cut="coconut", rind=0.16),
    "apple": dict(skin=(214, 30, 38), skin2=(245, 112, 62), flesh=(255, 246, 210), pith=(255, 250, 225), juice=(255, 240, 190),
                  shape=shape_round(1, 0.93), pat="blush", cut="apple", stem=True),
    "mango": dict(skin=(245, 122, 36), skin2=(112, 186, 52), flesh=(255, 186, 28), pith=(255, 206, 82), juice=(255, 182, 30),
                  shape=shape_round(0.85, 1.08), pat="gradient", cut="pit"),
    "strawberry": dict(skin=(226, 30, 50), skin2=(255, 236, 120), flesh=(255, 110, 120), pith=(255, 200, 200), juice=(235, 40, 60),
                       shape=shape_strawberry, pat="seeds", cut="strawberry", sepals=True),
    "kiwi": dict(skin=(132, 94, 54), skin2=(98, 70, 38), flesh=(142, 206, 52), pith=(240, 248, 210), juice=(150, 215, 60),
                 shape=shape_round(1.05, 0.88), pat="fuzz", cut="kiwi"),
    "lemon": dict(skin=(255, 228, 42), skin2=(238, 200, 24), flesh=(255, 240, 122), pith=(255, 250, 222), juice=(255, 240, 90),
                  shape=shape_lemon, pat="dimples", cut="segments"),
    "dragonfruit": dict(skin=(236, 40, 120), skin2=(120, 190, 60), flesh=(250, 250, 248), pith=(240, 120, 170), juice=(255, 120, 180),
                        shape=shape_round(0.9, 1.05), pat="scales", cut="dragon"),
    "papaya": dict(skin=(255, 176, 40), skin2=(120, 170, 50), flesh=(255, 128, 60), pith=(255, 190, 120), juice=(255, 140, 70),
                   shape=shape_round(0.78, 1.12), pat="gradient", cut="papaya"),
    "peach": dict(skin=(255, 160, 110), skin2=(240, 80, 80), flesh=(255, 196, 120), pith=(255, 214, 160), juice=(255, 180, 120),
                  shape=shape_round(1, 0.98), pat="peach", cut="pit", leaf=True),
    "grapes": dict(skin=(120, 50, 140), skin2=(170, 100, 190), flesh=(200, 230, 150), pith=(220, 240, 180), juice=(150, 70, 170),
                   shape=shape_grapes, pat="grapes", cut="grape", stem=True),
    "pear": dict(skin=(196, 214, 70), skin2=(240, 200, 60), flesh=(255, 248, 215), pith=(255, 252, 230), juice=(240, 245, 190),
                 shape=shape_pear, pat="speckle", cut="pear", stem=True),
    "avocado": dict(skin=(46, 92, 34), skin2=(28, 60, 22), flesh=(214, 232, 130), pith=(150, 190, 70), juice=(190, 220, 110),
                    shape=shape_pear, pat="bumpy", cut="avocado", rind=0.1),
    "pomegranate": dict(skin=(196, 30, 46), skin2=(150, 20, 36), flesh=(230, 40, 70), pith=(255, 230, 210), juice=(210, 30, 60),
                        shape=shape_round(1, 0.98), pat="blush", cut="arils", crownsmall=True),
}


def skin_pattern(img, mask, p):
    pat = p["pat"]
    w, h = img.size
    d = ImageDraw.Draw(img)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    if pat == "stripes":
        for i in range(-6, 7):
            x = C + i * RR * 0.34
            pts = [(x + math.sin(t / 6 * math.pi) * RR * 0.08, C - RR * 1.3 + t * RR * 0.45) for t in range(7)]
            ld.line(pts, fill=p["skin2"] + (255,), width=int(RR * 0.12))
    elif pat == "diamond":
        for i in range(-8, 9):
            ld.line([(C + i * RR * 0.3 - RR * 1.5, C - RR * 1.5), (C + i * RR * 0.3 + RR * 1.5, C + RR * 1.5)], fill=p["skin2"] + (255,), width=int(RR * 0.06))
            ld.line([(C + i * RR * 0.3 + RR * 1.5, C - RR * 1.5), (C + i * RR * 0.3 - RR * 1.5, C + RR * 1.5)], fill=p["skin2"] + (255,), width=int(RR * 0.06))
    elif pat == "scales":
        for i in range(26):
            a = rnd.uniform(0, 2 * math.pi)
            r = RR * math.sqrt(rnd.random()) * 0.9
            x, y = C + math.cos(a) * r, C + math.sin(a) * r * 1.1
            ld.polygon([(x - RR * 0.1, y + RR * 0.05), (x + RR * 0.1, y + RR * 0.05), (x + RR * 0.03, y - RR * 0.25)], fill=p["skin2"] + (255,))
    elif pat == "grapes":
        for (dx, dy, r) in GRAPE_BALLS:
            cx, cy = C + dx * RR, C + dy * RR
            ld.ellipse((cx - RR * r, cy - RR * r, cx + RR * r, cy + RR * r), outline=INK + (255,), width=int(RR * 0.035))
            ld.ellipse((cx - RR * r * 0.55, cy - RR * r * 0.6, cx - RR * r * 0.1, cy - RR * r * 0.25), fill=(255, 255, 255, 110))
    elif pat == "banana":
        ld.line([(C - RR * 1.1, C - RR * 0.1), (C, C - RR * 0.55), (C + RR * 1.1, C - RR * 0.1)], fill=(220, 180, 40, 255), width=int(RR * 0.05))
        ld.ellipse((C - RR * 1.28, C - RR * 0.3, C - RR * 1.08, C - RR * 0.05), fill=p["skin2"] + (255,))
    clipped = Image.new("RGBA", img.size, (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), ImageChops.multiply(mask, layer.getchannel("A")))
    img.alpha_composite(clipped)
    if pat == "dimples":
        speckle(img, mask, p["skin2"] + (255,), 160, RR * 0.025, 3)
    elif pat in ("fuzz", "fibre"):
        speckle(img, mask, p["skin2"] + (255,), 420, RR * 0.02, 5)
    elif pat == "seeds":
        speckle(img, mask, p["skin2"] + (255,), 45, RR * 0.03, 7)
    elif pat == "speckle":
        speckle(img, mask, (150, 120, 40, 255), 80, RR * 0.02, 9)
    elif pat == "bumpy":
        speckle(img, mask, p["skin2"] + (255,), 200, RR * 0.035, 11)
    elif pat in ("blush", "peach", "gradient"):
        arr = np.array(img, dtype=np.float32)
        y, x = np.mgrid[0:h, 0:w].astype(np.float32)
        t = np.clip((y - (C - RR)) / (2 * RR), 0, 1)
        if pat == "blush":
            t = np.clip(((x - C) / RR + 0.3) * 0.6, 0, 1)
        g = (t * 0.75)[:, :, None]
        tint = np.array(p["skin2"], dtype=np.float32)[None, None, :]
        m = (np.array(mask, dtype=np.float32) / 255.0)[:, :, None]
        arr[:, :, :3] = arr[:, :, :3] * (1 - g * m) + tint * (g * m)
        img.paste(Image.fromarray(arr.astype(np.uint8), "RGBA"))


def decorations(img, p):
    d = ImageDraw.Draw(img)
    top = C - RR * 1.0
    if p.get("crown"):
        for i in range(9):
            a = math.radians(-90 + (i - 4) * 14)
            L = RR * (0.95 if i % 2 else 0.7)
            bx, by = C + (i - 4) * RR * 0.06, C - RR * 0.95
            tip = (bx + math.cos(a) * L, by + math.sin(a) * L)
            d.polygon([(bx - RR * 0.1, by + RR * 0.05), tip, (bx + RR * 0.1, by + RR * 0.05)], fill=(60, 150, 55, 255), outline=INK + (255,))
    if p.get("crownsmall"):
        for i in range(5):
            bx = C + (i - 2) * RR * 0.09
            d.polygon([(bx - RR * 0.07, top + RR * 0.05), (bx, top - RR * 0.25), (bx + RR * 0.07, top + RR * 0.05)], fill=p["skin2"] + (255,), outline=INK + (255,))
    if p.get("stem"):
        d.line([(C, top + RR * 0.05), (C + RR * 0.1, top - RR * 0.35)], fill=(110, 72, 32, 255), width=int(RR * 0.1))
    if p.get("leaf") or p.get("stem"):
        d.ellipse((C + RR * 0.08, top - RR * 0.38, C + RR * 0.62, top - RR * 0.12), fill=(70, 160, 50, 255), outline=INK + (255,), width=int(RR * 0.03))
    if p.get("sepals"):
        for i in range(6):
            a = math.radians(i * 60 + 15)
            cx, cy = C, C - RR * 0.72
            d.polygon([(cx, cy), (cx + math.cos(a) * RR * 0.45, cy + math.sin(a) * RR * 0.25 - RR * 0.05), (cx + math.cos(a + 0.5) * RR * 0.2, cy + math.sin(a + 0.5) * RR * 0.12)],
                      fill=(70, 160, 50, 255), outline=INK + (255,))


def draw_fruit(name):
    p = FRUITS[name]
    mask = mask_from(p["shape"])
    img = canvas()
    fill_mask(img, mask, p["skin"])
    skin_pattern(img, mask, p)
    img = shade(img, mask)
    img = outline(img, mask, 7)
    decorations(img, p)
    return finish(img), mask


def draw_cut(name, mask):
    """The fruit's cut face: same silhouette, rind ring, pith and patterned flesh."""
    p = FRUITS[name]
    img = canvas()
    fill_mask(img, mask, p["skin"])
    rind = p.get("rind", 0.06)
    inner = mask.filter(ImageFilter.MinFilter(15))
    steps = max(1, int(RR * rind / 7))
    for _ in range(steps):
        inner = inner.filter(ImageFilter.MinFilter(15))
    fill_mask(img, inner, p["pith"])
    flesh = inner
    for _ in range(max(1, int(RR * 0.06 / 7))):
        flesh = flesh.filter(ImageFilter.MinFilter(15))
    fill_mask(img, flesh, p["flesh"])
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cut = p["cut"]
    r = random.Random(name)
    if cut == "seeds":
        for i in range(14):
            a = i / 14 * 2 * math.pi
            x, y = C + math.cos(a) * RR * 0.55 * 1.1, C + math.sin(a) * RR * 0.5
            d.ellipse((x - RR * 0.05, y - RR * 0.08, x + RR * 0.05, y + RR * 0.08), fill=(30, 20, 15, 255))
    elif cut == "segments":
        for i in range(10):
            a = i / 10 * 2 * math.pi
            d.line([(C, C), (C + math.cos(a) * RR * 1.2, C + math.sin(a) * RR * 1.2)], fill=p["pith"] + (255,), width=int(RR * 0.045))
        d.ellipse((C - RR * 0.1, C - RR * 0.1, C + RR * 0.1, C + RR * 0.1), fill=p["pith"] + (255,))
    elif cut == "core":
        d.ellipse((C - RR * 0.22, C - RR * 0.22, C + RR * 0.22, C + RR * 0.22), fill=p["pith"] + (255,))
    elif cut == "coconut":
        d.ellipse((C - RR * 0.6, C - RR * 0.6, C + RR * 0.6, C + RR * 0.6), fill=(232, 240, 244, 255))
    elif cut == "apple":
        d.ellipse((C - RR * 0.28, C - RR * 0.28, C + RR * 0.28, C + RR * 0.28), fill=(240, 226, 170, 255))
        for i in range(5):
            a = i / 5 * 2 * math.pi
            x, y = C + math.cos(a) * RR * 0.15, C + math.sin(a) * RR * 0.15
            d.ellipse((x - RR * 0.04, y - RR * 0.06, x + RR * 0.04, y + RR * 0.06), fill=(80, 45, 20, 255))
    elif cut == "pit":
        d.ellipse((C - RR * 0.25, C - RR * 0.4, C + RR * 0.25, C + RR * 0.4), fill=(200, 140, 70, 255))
    elif cut == "strawberry":
        d.ellipse((C - RR * 0.3, C - RR * 0.45, C + RR * 0.3, C + RR * 0.45), fill=(255, 220, 220, 255))
    elif cut == "kiwi":
        d.ellipse((C - RR * 0.25, C - RR * 0.2, C + RR * 0.25, C + RR * 0.2), fill=p["pith"] + (255,))
        for i in range(34):
            a = i / 34 * 2 * math.pi
            x, y = C + math.cos(a) * RR * 0.42, C + math.sin(a) * RR * 0.34
            d.ellipse((x - RR * 0.02, y - RR * 0.04, x + RR * 0.02, y + RR * 0.04), fill=(25, 20, 10, 255))
    elif cut == "dragon":
        for _ in range(140):
            a, rr = r.uniform(0, 2 * math.pi), RR * 0.8 * math.sqrt(r.random())
            x, y = C + math.cos(a) * rr, C + math.sin(a) * rr * 1.1
            d.ellipse((x - RR * 0.015, y - RR * 0.015, x + RR * 0.015, y + RR * 0.015), fill=(20, 20, 20, 255))
    elif cut == "papaya":
        d.ellipse((C - RR * 0.3, C - RR * 0.55, C + RR * 0.3, C + RR * 0.55), fill=(255, 170, 110, 255))
        for _ in range(40):
            x, y = C + r.uniform(-0.2, 0.2) * RR, C + r.uniform(-0.45, 0.45) * RR
            d.ellipse((x - RR * 0.04, y - RR * 0.04, x + RR * 0.04, y + RR * 0.04), fill=(25, 20, 20, 255))
    elif cut == "grape":
        for (dx, dy, rr) in GRAPE_BALLS:
            cx, cy = C + dx * RR, C + dy * RR
            d.ellipse((cx - RR * rr * 0.7, cy - RR * rr * 0.7, cx + RR * rr * 0.7, cy + RR * rr * 0.7), fill=p["flesh"] + (255,))
    elif cut == "pear":
        d.ellipse((C - RR * 0.2, C - RR * 0.1, C + RR * 0.2, C + RR * 0.35), fill=(240, 228, 180, 255))
    elif cut == "avocado":
        d.ellipse((C - RR * 0.38, C - RR * 0.15, C + RR * 0.38, C + RR * 0.6), fill=(120, 72, 40, 255))
    elif cut == "arils":
        for _ in range(90):
            a, rr = r.uniform(0, 2 * math.pi), RR * 0.75 * math.sqrt(r.random())
            x, y = C + math.cos(a) * rr, C + math.sin(a) * rr
            d.ellipse((x - RR * 0.07, y - RR * 0.09, x + RR * 0.07, y + RR * 0.09), fill=(200, 20, 50, 255), outline=(255, 120, 140, 255))
    clipped = Image.new("RGBA", img.size, (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), ImageChops.multiply(flesh, layer.getchannel("A")))
    img.alpha_composite(clipped)
    img = shade(img, mask, strength=0.3)
    img = outline(img, mask, 7)
    return img


def halves(cut_img):
    """Top and bottom halves of the cut face; each keeps the full canvas so positions line up."""
    w, h = cut_img.size
    top = cut_img.copy()
    bottom = cut_img.copy()
    m_top = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m_top).rectangle((0, 0, w, h // 2), fill=255)
    m_bot = ImageChops.invert(m_top)
    top.putalpha(ImageChops.multiply(top.getchannel("A"), m_top))
    bottom.putalpha(ImageChops.multiply(bottom.getchannel("A"), m_bot))
    # dark edge along the cut line for depth
    for im, y0 in ((top, h // 2 - 6 * K), (bottom, h // 2)):
        edge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(edge).rectangle((0, y0, w, y0 + 6 * K), fill=INK + (150,))
        edge.putalpha(ImageChops.multiply(edge.getchannel("A"), im.getchannel("A")))
        im.alpha_composite(edge)
    return finish(top), finish(bottom)


# =========================================================================== power-ups, bomb, fx

POWERUPS = {
    "golden": ((255, 200, 40), (255, 245, 170)),
    "frozen": ((90, 200, 255), (225, 248, 255)),
    "double": ((255, 90, 200), (255, 220, 245)),
    "frenzy": ((255, 120, 30), (255, 230, 150)),
    "life": ((235, 40, 70), (255, 200, 210)),
    "time": ((80, 220, 120), (220, 255, 230)),
    "shield": ((90, 120, 255), (220, 230, 255)),
}


def draw_icon(d, kind, col):
    w = int(RR * 0.11)
    if kind == "golden":
        for i in range(5):
            a = math.radians(-90 + i * 72)
            b = math.radians(-90 + i * 72 + 36)
            pass
        pts = []
        for i in range(10):
            a = math.radians(-90 + i * 36)
            r = RR * (0.5 if i % 2 == 0 else 0.22)
            pts.append((C + math.cos(a) * r, C + math.sin(a) * r))
        d.polygon(pts, fill=col, outline=INK, width=int(RR * 0.04))
    elif kind == "frozen":
        for i in range(3):
            a = math.radians(i * 60)
            dx, dy = math.cos(a) * RR * 0.5, math.sin(a) * RR * 0.5
            d.line([(C - dx, C - dy), (C + dx, C + dy)], fill=col, width=w)
            for s in (-1, 1):
                ex, ey = C + s * dx * 0.7, C + s * dy * 0.7
                for b in (-0.6, 0.6):
                    d.line([(ex, ey), (ex + math.cos(a + b + (math.pi if s < 0 else 0)) * RR * 0.16 * s * -1, ey + math.sin(a + b + (math.pi if s < 0 else 0)) * RR * 0.16 * s * -1)], fill=col, width=int(w * 0.7))
    elif kind == "double":
        f = ImageFont.truetype(FONT, int(RR * 0.75))
        d.text((C, C), "x2", font=f, fill=col, anchor="mm", stroke_width=int(RR * 0.05), stroke_fill=INK)
    elif kind == "frenzy":
        for i in range(8):
            a = math.radians(i * 45)
            d.line([(C + math.cos(a) * RR * 0.18, C + math.sin(a) * RR * 0.18), (C + math.cos(a) * RR * 0.55, C + math.sin(a) * RR * 0.55)], fill=col, width=w)
        d.ellipse((C - RR * 0.2, C - RR * 0.2, C + RR * 0.2, C + RR * 0.2), fill=col)
    elif kind == "life":
        pts = []
        for i in range(60):
            t = i / 60 * 2 * math.pi
            x = 16 * math.sin(t) ** 3
            y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
            pts.append((C + x / 16 * RR * 0.5, C - y / 16 * RR * 0.5))
        d.polygon(pts, fill=col, outline=INK, width=int(RR * 0.04))
    elif kind == "time":
        d.ellipse((C - RR * 0.5, C - RR * 0.5, C + RR * 0.5, C + RR * 0.5), outline=col, width=w)
        d.line([(C, C), (C, C - RR * 0.32)], fill=col, width=w)
        d.line([(C, C), (C + RR * 0.24, C + RR * 0.1)], fill=col, width=w)
    elif kind == "shield":
        d.polygon([(C, C - RR * 0.55), (C + RR * 0.45, C - RR * 0.38), (C + RR * 0.38, C + RR * 0.2), (C, C + RR * 0.58),
                   (C - RR * 0.38, C + RR * 0.2), (C - RR * 0.45, C - RR * 0.38)], fill=col, outline=INK, width=int(RR * 0.04))


def draw_powerup(kind):
    base, light = POWERUPS[kind]
    img = canvas()
    # glow
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((C - RR * 1.35, C - RR * 1.35, C + RR * 1.35, C + RR * 1.35), fill=base + (150,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(RR * 0.18)))
    mask = mask_from(lambda d, f: ell(d, f, RR * 0.95, RR * 0.95))
    orb = canvas()
    fill_mask(orb, mask, base)
    orb = shade(orb, mask, strength=0.45)
    ring = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(ring).ellipse((C - RR * 0.82, C - RR * 0.82, C + RR * 0.82, C + RR * 0.82), outline=light + (200,), width=int(RR * 0.05))
    orb.alpha_composite(ring)
    draw_icon(ImageDraw.Draw(orb), kind, (255, 255, 255) if kind != "golden" else (255, 250, 210))
    orb = outline(orb, mask, 7)
    img.alpha_composite(orb)
    return finish(img), mask


def draw_bomb():
    img = canvas()
    d = ImageDraw.Draw(img)
    rb = RR * 0.82
    for i in range(12):
        a = i / 12 * 2 * math.pi + 0.2
        tip = (C + math.cos(a) * rb * 1.45, C + math.sin(a) * rb * 1.45 + RR * 0.08)
        b1 = (C + math.cos(a - 0.2) * rb * 0.9, C + math.sin(a - 0.2) * rb * 0.9 + RR * 0.08)
        b2 = (C + math.cos(a + 0.2) * rb * 0.9, C + math.sin(a + 0.2) * rb * 0.9 + RR * 0.08)
        d.polygon([b1, tip, b2], fill=(220, 32, 32, 255), outline=INK + (255,), width=int(RR * 0.03))
    mask = mask_from(lambda dd, f: ell(dd, f, rb, rb, C, C + RR * 0.08))
    body = canvas()
    fill_mask(body, mask, (36, 34, 44))
    body = shade(body, mask, strength=0.5)
    bd = ImageDraw.Draw(body)
    bd.line([(C + rb * 0.25, C - rb * 0.85), (C + rb * 0.55, C - rb * 1.4)], fill=(222, 192, 140, 255), width=int(RR * 0.12))
    f = ImageFont.truetype(FONT, int(RR * 0.5))
    bd.text((C, C + RR * 0.12), "!", font=f, fill=(255, 70, 60, 255), anchor="mm")
    body = outline(body, mask, 7)
    img.alpha_composite(body)
    return finish(img)


def soft_dot(size=64):
    y, x = np.mgrid[0:size, 0:size]
    d = np.sqrt((x - size / 2 + 0.5) ** 2 + (y - size / 2 + 0.5) ** 2) / (size / 2)
    a = np.clip(1 - d, 0, 1) ** 1.5
    arr = np.zeros((size, size, 4), np.uint8)
    arr[:, :, :3] = 255
    arr[:, :, 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def splat():
    s = 256
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)
    r = random.Random(4)
    d.ellipse((s * 0.28, s * 0.28, s * 0.72, s * 0.72), fill=255)
    for _ in range(16):
        a = r.uniform(0, 2 * math.pi)
        dist = r.uniform(0.18, 0.44) * s
        rr = r.uniform(0.025, 0.07) * s
        x, y = s / 2 + math.cos(a) * dist, s / 2 + math.sin(a) * dist
        d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=255)
        d.line([(s / 2, s / 2), (x, y)], fill=255, width=int(rr * 1.1))
    m = m.filter(ImageFilter.GaussianBlur(2))
    out = Image.new("RGBA", (s, s), (255, 255, 255, 0))
    out.putalpha(m.point(lambda v: int(v * 0.95)))
    return out


def ring():
    s = 256
    y, x = np.mgrid[0:s, 0:s]
    r = np.sqrt((x - s / 2 + 0.5) ** 2 + (y - s / 2 + 0.5) ** 2) / (s / 2)
    a = np.exp(-((r - 0.82) / 0.08) ** 2) + np.clip(1 - r, 0, 1) * 0.25
    arr = np.zeros((s, s, 4), np.uint8)
    arr[:, :, :3] = 255
    arr[:, :, 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def star():
    s = 64
    img = Image.new("RGBA", (s * K, s * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = s * K / 2
    pts = []
    for i in range(8):
        a = math.radians(-90 + i * 45)
        r = s * K * (0.48 if i % 2 == 0 else 0.12)
        pts.append((c + math.cos(a) * r, c + math.sin(a) * r))
    d.polygon(pts, fill=(255, 255, 255, 255))
    return img.resize((s, s), Image.LANCZOS)


# =========================================================================== backgrounds

BG_W, BG_H = 1170, 2532


def grad(top, bottom, w=BG_W, h=BG_H):
    t = np.linspace(0, 1, h, dtype=np.float32)[:, None, None]
    a = np.array(top, np.float32)[None, None, :] * (1 - t) + np.array(bottom, np.float32)[None, None, :] * t
    return np.repeat(a, w, axis=1)


def vignette(arr, s=0.5):
    h, w, _ = arr.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((x - w / 2) / (w / 2)) ** 2 + ((y - h / 2) / (h / 2)) ** 2)
    return arr * (1 - s * np.clip(d - 0.4, 0, 1))[:, :, None]


def to_img(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def palm(d, base, angle, length, width, col):
    bx, by = base
    dx, dy = math.cos(angle), math.sin(angle)
    nx, ny = -dy, dx
    pts = []
    for i in range(19):
        t = i / 18
        bend = math.sin(t * math.pi * 0.9) * length * 0.12
        pts.append((bx + dx * length * t + nx * bend, by + dy * length * t + ny * bend))
    d.line(pts, fill=col, width=max(4, int(width * 0.08)))
    for i in range(2, 18):
        t = i / 18
        px, py = pts[i]
        L = width * (1 - t) * 1.15 + width * 0.15
        for side in (-1, 1):
            a = angle + side * (1.0 - 0.3 * t)
            d.polygon([(px, py), (px + math.cos(a) * L, py + math.sin(a) * L + L * 0.25), (px + dx * L * 0.16, py + dy * L * 0.16)], fill=col)


def bg_tropical():
    img = to_img(vignette(grad((16, 52, 66), (40, 18, 66)), 0.45)).convert("RGBA")
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    sil = (8, 24, 28, 240)
    for a in (0.15, 0.55, 0.95, -0.25):
        palm(d, (-40, BG_H * 0.05), a, 720, 190, sil)
    for a in (math.pi - 0.15, math.pi - 0.55, math.pi - 0.95, math.pi + 0.25):
        palm(d, (BG_W + 40, BG_H * 0.09), a, 720, 190, sil)
    for a in (-0.6, -0.25, -1.0):
        palm(d, (-30, BG_H + 30), a, 800, 210, sil)
    for a in (math.pi + 0.6, math.pi + 0.25, math.pi + 1.0):
        palm(d, (BG_W + 30, BG_H + 30), a, 800, 210, sil)
    img.alpha_composite(layer)
    return img


def bg_kitchen():
    w, h = BG_W, BG_H
    arr = np.zeros((h, w, 3), np.float32)
    r = random.Random(2)
    plank = 195
    for i in range(0, w, plank):
        base = np.array([130, 78, 42], np.float32) * r.uniform(0.85, 1.1)
        y = np.arange(h, dtype=np.float32)[:, None]
        x = np.arange(min(plank, w - i), dtype=np.float32)[None, :]
        grain = 0.88 + 0.12 * np.sin(x * 0.09 + np.sin(y * 0.004 + i) * 6 + y * 0.002)
        arr[:, i:i + plank] = base[None, None, :] * grain[:, :, None]
        arr[:, i:i + 5] *= 0.55
    arr = vignette(arr, 0.55)
    return to_img(arr).convert("RGBA")


def bg_bamboo():
    w, h = BG_W, BG_H
    img = to_img(vignette(grad((30, 70, 40), (12, 36, 24)), 0.5)).convert("RGBA")
    d = ImageDraw.Draw(img)
    r = random.Random(3)
    for layer, (col, wd) in enumerate([((40, 96, 48), 60), ((62, 130, 60), 90), ((90, 160, 70), 120)]):
        for _ in range(7 - layer * 2):
            x = r.uniform(0, w)
            d.rectangle((x, 0, x + wd, h), fill=col)
            y = r.uniform(-200, 0)
            while y < h:
                d.rectangle((x - 4, y, x + wd + 4, y + 14), fill=tuple(int(c * 0.7) for c in col))
                y += r.uniform(300, 420)
    return img


def bg_sunset():
    w, h = BG_W, BG_H
    sky = grad((255, 120, 90), (255, 200, 120), w, int(h * 0.58))
    sea = grad((60, 110, 160), (30, 60, 110), w, int(h * 0.2))
    sand = grad((230, 190, 130), (200, 150, 90), w, h - sky.shape[0] - sea.shape[0])
    arr = np.concatenate([sky, sea, sand], axis=0)
    img = to_img(vignette(arr, 0.4)).convert("RGBA")
    d = ImageDraw.Draw(img)
    sy = int(h * 0.58)
    d.ellipse((w / 2 - 230, sy - 260, w / 2 + 230, sy + 200), fill=(255, 230, 150, 255))
    d.rectangle((0, sy, w, sy + int(h * 0.2)), fill=(50, 95, 150, 255))
    for i in range(14):
        y = sy + 20 + i * 30
        d.line((w / 2 - 200 + i * 8, y, w / 2 + 200 - i * 8, y), fill=(255, 200, 140, 180), width=6)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    palm(ImageDraw.Draw(layer), (w * 0.12, h * 0.78), -1.2, 900, 220, (30, 20, 30, 235))
    img.alpha_composite(layer)
    return img


def bg_neon():
    w, h = BG_W, BG_H
    img = to_img(grad((12, 6, 30), (30, 6, 46))).convert("RGBA")
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    hz = h * 0.62
    for i in range(-14, 15):
        d.line((w / 2 + i * 40, hz, w / 2 + i * 260, h), fill=(255, 60, 200, 200), width=4)
    y = hz
    step = 12
    while y < h:
        d.line((0, y, w, y), fill=(60, 220, 255, 200), width=4)
        step *= 1.25
        y += step
    d.ellipse((w / 2 - 300, hz - 420, w / 2 + 300, hz + 180), outline=(255, 120, 60, 255), width=16)
    glow = layer.filter(ImageFilter.GaussianBlur(10))
    img.alpha_composite(glow)
    img.alpha_composite(layer)
    return img


def bg_jungle():
    w, h = BG_W, BG_H
    img = to_img(vignette(grad((20, 60, 34), (8, 30, 20)), 0.5)).convert("RGBA")
    r = random.Random(5)
    for layer_i, col in enumerate([(24, 70, 36), (34, 96, 44), (50, 126, 54)]):
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for _ in range(26):
            x, y = r.uniform(-100, w + 100), r.choice([r.uniform(-100, h * 0.25), r.uniform(h * 0.75, h + 100)])
            a = r.uniform(0, 2 * math.pi)
            L = r.uniform(160, 320)
            d.polygon([(x, y), (x + math.cos(a + 0.35) * L * 0.6, y + math.sin(a + 0.35) * L * 0.6), (x + math.cos(a) * L, y + math.sin(a) * L),
                       (x + math.cos(a - 0.35) * L * 0.6, y + math.sin(a - 0.35) * L * 0.6)], fill=col + (255,))
        img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(2 - layer_i * 0.5)))
    return img


def bg_frozen():
    w, h = BG_W, BG_H
    img = to_img(vignette(grad((120, 190, 230), (40, 80, 140)), 0.45)).convert("RGBA")
    d = ImageDraw.Draw(img)
    r = random.Random(6)
    for _ in range(9):
        x, y = r.uniform(0, w), r.choice([r.uniform(0, h * 0.2), r.uniform(h * 0.8, h)])
        s = r.uniform(60, 140)
        for i in range(3):
            a = math.radians(i * 60)
            d.line((x - math.cos(a) * s, y - math.sin(a) * s, x + math.cos(a) * s, y + math.sin(a) * s), fill=(235, 248, 255, 160), width=8)
    for _ in range(260):
        x, y, s = r.uniform(0, w), r.uniform(0, h), r.uniform(2, 7)
        d.ellipse((x - s, y - s, x + s, y + s), fill=(255, 255, 255, 200))
    d.polygon([(0, h), (0, h * 0.86), (w * 0.3, h * 0.9), (w * 0.6, h * 0.85), (w, h * 0.9), (w, h)], fill=(225, 240, 252, 255))
    return img


def bg_volcano():
    w, h = BG_W, BG_H
    img = to_img(vignette(grad((60, 14, 20), (20, 8, 12)), 0.4)).convert("RGBA")
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.polygon([(w * -0.1, h), (w * 0.42, h * 0.7), (w * 0.58, h * 0.7), (w * 1.1, h)], fill=(30, 16, 18, 255))
    d.polygon([(w * 0.42, h * 0.7), (w * 0.47, h * 0.78), (w * 0.5, h * 0.73), (w * 0.54, h * 0.8), (w * 0.58, h * 0.7)], fill=(255, 110, 30, 255))
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((w * 0.25, h * 0.58, w * 0.75, h * 0.8), fill=(255, 90, 20, 140))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(80)))
    img.alpha_composite(layer)
    r = random.Random(7)
    d2 = ImageDraw.Draw(img)
    for _ in range(120):
        x, y, s = r.uniform(0, w), r.uniform(0, h * 0.7), r.uniform(2, 6)
        d2.ellipse((x - s, y - s, x + s, y + s), fill=(255, r.randint(120, 200), 40, 220))
    return img


THEMES = {"tropical": bg_tropical, "kitchen": bg_kitchen, "bamboo": bg_bamboo, "sunset": bg_sunset,
          "neon": bg_neon, "jungle": bg_jungle, "frozen": bg_frozen, "volcano": bg_volcano}


# =========================================================================== branding

def gradient_text(size, text, font, colors, stroke):
    w, h = size
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    bbox = md.textbbox((0, 0), text, font=font, stroke_width=stroke)
    tx = (w - (bbox[2] - bbox[0])) // 2 - bbox[0]
    ty = (h - (bbox[3] - bbox[1])) // 2 - bbox[1]
    md.text((tx, ty), text, font=font, fill=255)
    out_m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(out_m).text((tx, ty), text, font=font, fill=255, stroke_width=stroke, stroke_fill=255)
    fill = to_img(grad(colors[0], colors[1], w, h)).convert("RGBA")
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sh.paste(Image.new("RGBA", (w, h), (0, 0, 0, 150)), (8, 12), out_m)
    layer.alpha_composite(sh.filter(ImageFilter.GaussianBlur(4)))
    layer.paste(Image.new("RGBA", (w, h), INK + (255,)), (0, 0), out_m)
    layer.paste(fill, (0, 0), mask)
    return layer


def make_logo():
    w, h = 1200, 600
    logo = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    f1 = ImageFont.truetype(FONT, 170)
    f2 = ImageFont.truetype(FONT, 168)
    logo.alpha_composite(gradient_text((w, 260), "FRUIT", f1, (CREAM, (255, 214, 150)), 18), (0, 20))
    logo.alpha_composite(gradient_text((w, 280), "SLASHER", f2, (MANGO, MAGENTA), 18), (0, 260))
    streak = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(streak)
    for wd, a in ((36, 60), (22, 140), (10, 255)):
        sd.line([(110, 500), (1110, 90)], fill=(255, 255, 255, a), width=wd)
    logo.alpha_composite(streak.filter(ImageFilter.GaussianBlur(1.5)))
    dd = ImageDraw.Draw(logo)
    for (x, y, r, c) in [(1090, 70, 18, LIME), (1140, 125, 11, MANGO), (1050, 40, 9, MAGENTA), (90, 530, 13, LIME), (55, 560, 8, MANGO)]:
        dd.ellipse((x - r - 4, y - r - 4, x + r + 4, y + r + 4), fill=INK)
        dd.ellipse((x - r, y - r, x + r, y + r), fill=c)
    return logo


def make_icon(fruit_imgs):
    s = 1024 * 2
    arr = np.zeros((s, s, 3), np.float32)
    y, x = np.mgrid[0:s, 0:s].astype(np.float32)
    d = np.sqrt((x - s * 0.5) ** 2 + (y - s * 0.45) ** 2) / s
    inner, outer = np.array([255, 196, 60], np.float32), np.array([235, 50, 110], np.float32)
    t = np.clip(d * 1.6, 0, 1)[:, :, None]
    arr = inner * (1 - t) + outer * t
    icon = to_img(arr).convert("RGBA")
    # big watermelon halves splitting apart along the blade
    p = FRUITS["watermelon"]
    big = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    cx, cy, r = s * 0.5, s * 0.55, s * 0.33
    for sign in (-1, 1):
        half = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        hd = ImageDraw.Draw(half)
        ox, oy = sign * s * 0.05, sign * s * 0.05
        hd.ellipse((cx - r - 22 + ox, cy - r - 22 + oy, cx + r + 22 + ox, cy + r + 22 + oy), fill=INK)
        hd.ellipse((cx - r + ox, cy - r + oy, cx + r + ox, cy + r + oy), fill=p["skin"])
        hd.ellipse((cx - r * 0.9 + ox, cy - r * 0.9 + oy, cx + r * 0.9 + ox, cy + r * 0.9 + oy), fill=p["pith"])
        hd.ellipse((cx - r * 0.82 + ox, cy - r * 0.82 + oy, cx + r * 0.82 + ox, cy + r * 0.82 + oy), fill=p["flesh"])
        rr = random.Random(sign)
        for i in range(16):
            a = i / 16 * 2 * math.pi
            px, py = cx + ox + math.cos(a) * r * 0.55, cy + oy + math.sin(a) * r * 0.55
            hd.ellipse((px - 16, py - 26, px + 16, py + 26), fill=(30, 20, 15))
        m = Image.new("L", (s, s), 0)
        poly = [(0, 0), (s, 0), (0, s)] if sign < 0 else [(s, 0), (s, s), (0, s)]
        ImageDraw.Draw(m).polygon(poly, fill=255)
        half.putalpha(ImageChops.multiply(half.getchannel("A"), m))
        hl = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        ImageDraw.Draw(hl).ellipse((cx - r * 0.6 + ox, cy - r * 0.72 + oy, cx - r * 0.05 + ox, cy - r * 0.3 + oy), fill=(255, 255, 255, 60))
        hl = hl.filter(ImageFilter.GaussianBlur(40))
        hl.putalpha(ImageChops.multiply(hl.getchannel("A"), half.getchannel("A")))
        half.alpha_composite(hl)
        big.alpha_composite(half)
    icon.alpha_composite(big)
    # flying pieces
    for name, (px, py, sc, rot) in {"orange": (0.17, 0.2, 0.42, 20), "lemon": (0.84, 0.82, 0.34, -30), "kiwi": (0.84, 0.18, 0.32, 40),
                                     "strawberry": (0.14, 0.82, 0.34, -15)}.items():
        im = fruit_imgs[name].resize((int(SPR * sc * 2 * 1.9), int(SPR * sc * 2 * 1.9)), Image.LANCZOS).rotate(rot, resample=Image.BICUBIC)
        icon.alpha_composite(im, (int(px * s - im.width / 2), int(py * s - im.height / 2)))
    # juice droplets
    dd = ImageDraw.Draw(icon)
    rr = random.Random(9)
    for _ in range(26):
        a = rr.uniform(0, 2 * math.pi)
        dist = rr.uniform(0.3, 0.46) * s
        x, y, q = s / 2 + math.cos(a) * dist, s * 0.55 + math.sin(a) * dist * 0.8, rr.uniform(10, 28)
        dd.ellipse((x - q, y - q, x + q, y + q), fill=(240, 50, 70, 230))
    # glowing blade trail
    glow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.line([(s * 0.08, s * 0.95), (s * 0.95, s * 0.12)], fill=(160, 255, 255, 200), width=110)
    icon.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
    core = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)
    cd.polygon([(s * 0.06, s * 0.97), (s * 0.97, s * 0.1), (s * 0.95, s * 0.14), (s * 0.1, s * 0.98)], fill=(255, 255, 255, 255))
    icon.alpha_composite(core.filter(ImageFilter.GaussianBlur(3)))
    return icon.convert("RGB").resize((1024, 1024), Image.LANCZOS)


# =========================================================================== asset catalog

def imageset(name, img, fmt="png", quality=90):
    folder = os.path.join(XC, name + ".imageset")
    os.makedirs(folder, exist_ok=True)
    fn = name + "." + fmt
    if fmt == "jpg":
        img.convert("RGB").save(os.path.join(folder, fn), quality=quality)
    else:
        img.save(os.path.join(folder, fn))
    json.dump({"images": [{"idiom": "universal", "filename": fn}], "info": {"author": "xcode", "version": 1}},
              open(os.path.join(folder, "Contents.json"), "w"), indent=2)


def colorset(name, rgb):
    folder = os.path.join(XC, name + ".colorset")
    os.makedirs(folder, exist_ok=True)
    comp = {"red": f"{rgb[0] / 255:.3f}", "green": f"{rgb[1] / 255:.3f}", "blue": f"{rgb[2] / 255:.3f}", "alpha": "1.000"}
    json.dump({"colors": [{"idiom": "universal", "color": {"color-space": "srgb", "components": comp}}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(folder, "Contents.json"), "w"), indent=2)


def catalog_root():
    os.makedirs(XC, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(XC, "Contents.json"), "w"), indent=2)
    os.makedirs(ATLAS, exist_ok=True)


# =========================================================================== audio

SR = 44100


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def lowpass(x, cutoff):
    alpha = 1 - math.exp(-2 * math.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def pluck(freq, dur, bright=1.0):
    t = t_axis(dur)
    tone = (np.sin(2 * np.pi * freq * t) + 0.45 * bright * np.sin(2 * np.pi * freq * 4 * t) * np.exp(-t * 18)
            + 0.25 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t * 6))
    return tone * np.exp(-t * 5.5) * np.minimum(1, t * 400)


def write_m4a(name, samples):
    samples = np.asarray(samples, np.float64)
    samples = samples / (np.max(np.abs(samples)) or 1) * 0.89
    tmp = f"/tmp/{name}.wav"
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((samples * 32767).astype(np.int16).tobytes())
    out = os.path.join(SOUNDS, name + ".m4a")
    subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "aac", "-b:a", "128k", out])


def convert_existing(src, name, bitrate="128k"):
    out = os.path.join(SOUNDS, name + ".m4a")
    subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-c:a", "aac", "-b:a", bitrate, out])


def make_audio():
    os.makedirs(SOUNDS, exist_ok=True)
    android = os.path.join(os.path.dirname(ROOT), "fruitslasha", "Assets", "Resources", "Audio")
    reuse = {"slice_1": "slice1", "slice_2": "slice2", "slice_3": "slice3", "swipe": "swipe", "combo": "combo",
             "bomb_fuse": "fuse", "bomb_explode": "explosion", "launch": "launch", "gameover": "gameover",
             "click": "click", "tick": "tick", "wave_clear": "levelclear", "start": "start", "life_lost": "lifelost",
             "music_menu": "music_menu", "music_game": "music_game", "bomb_launch": "bomblaunch"}
    if os.path.isdir(android):
        for src, dst in reuse.items():
            convert_existing(os.path.join(android, src + ".wav"), dst, "96k" if src.startswith("music") else "128k")
    else:
        print("Android audio not found; only new sounds generated")
    # New sounds for iOS-only features
    t = t_axis(0.7)
    shimmer = sum(pluck(f, 0.7, 1.4) * (0.8 - i * 0.1) for i, f in enumerate([880, 1108.7, 1318.5, 1760]))
    write_m4a("powerup", shimmer + np.random.RandomState(1).uniform(-1, 1, len(t)) * np.exp(-t * 8) * 0.04)
    c = np.zeros(int(0.35 * SR))
    for i, f in enumerate([1318.5, 1975.5]):
        p = pluck(f, 0.25, 1.5)
        s = int(i * 0.07 * SR)
        c[s:s + len(p)] += p
    write_m4a("coin", c)
    hs = np.zeros(int(1.6 * SR))
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.5, 1568]):
        p = pluck(f, 0.9, 1.2)
        s = int(i * 0.1 * SR)
        hs[s:s + len(p)] += p * (0.6 + i * 0.08)
    write_m4a("highscore", hs)
    t = t_axis(0.45)
    sweep = np.sin(2 * np.pi * np.cumsum(np.geomspace(2400, 500, len(t))) / SR) * np.exp(-t * 6)
    write_m4a("freeze", sweep + lowpass(np.random.RandomState(2).uniform(-1, 1, len(t)), 6000) * np.exp(-t * 7) * 0.5)
    t = t_axis(0.25)
    write_m4a("critical", pluck(1760, 0.25, 2) + np.sin(2 * np.pi * 2637 * t) * np.exp(-t * 20) * 0.5)
    t = t_axis(0.5)
    beat = np.sin(2 * np.pi * 60 * t) * (np.exp(-t * 25) + 0.7 * np.exp(-np.clip(t - 0.18, 0, None) * 25) * (t > 0.18))
    write_m4a("heartbeat", beat)
    t = t_axis(0.35)
    write_m4a("shieldblock", np.sin(2 * np.pi * np.cumsum(np.geomspace(300, 900, len(t))) / SR) * np.exp(-t * 7)
              + pluck(1200, 0.35, 1.0) * 0.5)


# =========================================================================== main

def main():
    catalog_root()
    fruit_imgs = {}
    for name in FRUITS:
        whole, mask = draw_fruit(name)
        fruit_imgs[name] = whole
        save(whole, os.path.join(ATLAS, f"fruit_{name}.png"))
        a, b = halves(draw_cut(name, mask))
        save(a, os.path.join(ATLAS, f"fruit_{name}_a.png"))
        save(b, os.path.join(ATLAS, f"fruit_{name}_b.png"))
        imageset(f"icon_{name}", whole)
    for kind in POWERUPS:
        img, mask = draw_powerup(kind)
        save(img, os.path.join(ATLAS, f"power_{kind}.png"))
        full = img.copy()
        top, bot = full.copy(), full.copy()
        w, h = full.size
        mt = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mt).rectangle((0, 0, w, h // 2), fill=255)
        top.putalpha(ImageChops.multiply(top.getchannel("A"), mt))
        bot.putalpha(ImageChops.multiply(bot.getchannel("A"), ImageChops.invert(mt)))
        save(top, os.path.join(ATLAS, f"power_{kind}_a.png"))
        save(bot, os.path.join(ATLAS, f"power_{kind}_b.png"))
        imageset(f"icon_power_{kind}", img)
    save(draw_bomb(), os.path.join(ATLAS, "bomb.png"))
    save(soft_dot(), os.path.join(ATLAS, "fx_dot.png"))
    save(splat(), os.path.join(ATLAS, "fx_splat.png"))
    save(ring(), os.path.join(ATLAS, "fx_ring.png"))
    save(star(), os.path.join(ATLAS, "fx_star.png"))
    imageset("icon_bomb", draw_bomb())

    for name, fn in THEMES.items():
        imageset(f"bg_{name}", fn().convert("RGB"), "jpg", 85)

    logo = make_logo()
    imageset("Logo", logo)
    imageset("LaunchLogo", logo.resize((600, 300), Image.LANCZOS))
    colorset("LaunchBackground", (20, 40, 56))
    colorset("AccentColor", (182, 242, 74))

    icon = make_icon(fruit_imgs)
    folder = os.path.join(XC, "AppIcon.appiconset")
    os.makedirs(folder, exist_ok=True)
    icon.save(os.path.join(folder, "AppIcon-1024.png"))
    json.dump({"images": [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(folder, "Contents.json"), "w"), indent=2)
    os.makedirs(DOCS, exist_ok=True)
    icon.save(os.path.join(DOCS, "AppIcon-1024.png"))

    # preview sheet for the README
    sheet = Image.new("RGBA", (6 * 200, 4 * 200), (20, 40, 56, 255))
    items = list(fruit_imgs.values()) + [Image.open(os.path.join(ATLAS, f"power_{k}.png")) for k in POWERUPS]
    for i, im in enumerate(items[:24]):
        sheet.alpha_composite(im.resize((200, 200), Image.LANCZOS), ((i % 6) * 200, (i // 6) * 200))
    sheet.convert("RGB").save(os.path.join(DOCS, "sprites_preview.jpg"), quality=85)

    make_audio()
    print("assets generated")


if __name__ == "__main__":
    main()
