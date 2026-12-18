"""Builds App Store featuring artwork (5244x2950 16:9 and 3840x1646 21:9) from the game's own
procedural art, re-rendered at 3x sprite resolution so nothing is upscaled."""
import math, os, random, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCALE = 3

src = open(os.path.join(HERE, "generate_assets.py")).read()
src = src.split('if __name__ == "__main__":')[0]
src = src.replace("SPR = 320", f"SPR = {320 * SCALE}").replace("R = 108 ", f"R = {108 * SCALE} ")
src = src.replace("outline(img, mask, 7)", f"outline(img, mask, {7 * SCALE})")
src = src.replace("outline(orb, mask, 7)", f"outline(orb, mask, {7 * SCALE})")
src = src.replace("outline(body, mask, 7)", f"outline(body, mask, {7 * SCALE})")
src = src.replace("6 * K", f"{6 * SCALE} * K")
g = {"__file__": os.path.join(HERE, "generate_assets.py"), "__name__": "gen"}
exec(compile(src, "generate_assets_hr", "exec"), g)

NIGHT_TOP, NIGHT_BOT = (46, 20, 62), (14, 8, 26)
FONT = g["FONT"]
INK, CREAM, MANGO, MAGENTA, LIME = g["INK"], g["CREAM"], g["MANGO"], g["MAGENTA"], g["LIME"]


CACHE = os.environ.get("FS_ART_CACHE")


def sprite(name):
    if CACHE:
        paths = [os.path.join(CACHE, f"{name}_{k}.png") for k in ("whole", "top", "bottom")]
        if all(os.path.exists(p) for p in paths):
            return tuple(Image.open(p).convert("RGBA") for p in paths)
    whole, mask = g["draw_fruit"](name)
    cut = g["draw_cut"](name, mask)
    top, bottom = g["halves"](cut)
    if CACHE:
        os.makedirs(CACHE, exist_ok=True)
        for im, p in zip((whole, top, bottom), paths):
            im.save(p)
    return whole, top, bottom


def logo(scale):
    w, h = int(1200 * scale), int(600 * scale)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    f1 = ImageFont.truetype(FONT, int(170 * scale))
    f2 = ImageFont.truetype(FONT, int(168 * scale))
    out.alpha_composite(g["gradient_text"]((w, int(260 * scale)), "FRUIT", f1, (CREAM, (255, 214, 150)), int(18 * scale)), (0, int(20 * scale)))
    out.alpha_composite(g["gradient_text"]((w, int(280 * scale)), "SLASHER", f2, (MANGO, MAGENTA), int(18 * scale)), (0, int(260 * scale)))
    streak = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(streak)
    for wd, a in ((36, 60), (22, 140), (10, 255)):
        sd.line([(110 * scale, 500 * scale), (1110 * scale, 90 * scale)], fill=(255, 255, 255, a), width=int(wd * scale))
    out.alpha_composite(streak.filter(ImageFilter.GaussianBlur(1.5 * scale)))
    return out


def background(W, H, seed):
    y = np.linspace(0, 1, H)[:, None, None]
    top, bot = np.array(NIGHT_TOP, np.float32), np.array(NIGHT_BOT, np.float32)
    arr = np.broadcast_to(top * (1 - y) + bot * y, (H, W, 3)).copy()
    # warm glow behind the logo
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt(((xx - W / 2) / (W * 0.42)) ** 2 + ((yy - H * 0.48) / (H * 0.5)) ** 2)
    glow = np.clip(1 - d, 0, 1)[..., None] ** 2
    arr += glow * np.array([120, 40, 90], np.float32) * 0.6
    # vignette
    v = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    arr *= (1 - 0.45 * np.clip(v - 0.55, 0, 1))[..., None]
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert("RGBA")
    return img


def juice(canvas, x, y, color, size, seed):
    sp = g["splat"]().resize((int(size), int(size)), Image.LANCZOS)
    tint = Image.new("RGBA", sp.size, color + (0,))
    tint.putalpha(sp.getchannel("A").point(lambda v: int(v * 0.32)))
    canvas.alpha_composite(tint, (int(x - size / 2), int(y - size / 2)))
    r = random.Random(seed)
    d = ImageDraw.Draw(canvas)
    for _ in range(14):
        a = r.uniform(0, 2 * math.pi)
        dist = r.uniform(0.45, 1.1) * size
        rr = r.uniform(0.02, 0.05) * size
        cx, cy = x + math.cos(a) * dist, y + math.sin(a) * dist
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=color + (235,))


def place(canvas, img, x, y, size, angle):
    im = img.resize((int(size), int(size)), Image.LANCZOS).rotate(angle, resample=Image.BICUBIC, expand=True)
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sh.putalpha(im.getchannel("A").point(lambda v: int(v * 0.45)))
    sh = sh.filter(ImageFilter.GaussianBlur(size * 0.03))
    canvas.alpha_composite(sh, (int(x - im.width / 2 + size * 0.04), int(y - im.height / 2 + size * 0.07)))
    canvas.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))


def blade(canvas, pts, width):
    W, H = canvas.size
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    n = len(pts)
    for wd, col in ((3.2, (255, 120, 40, 70)), (1.9, (255, 170, 60, 140)), (1.0, (255, 235, 190, 255)), (0.45, (255, 255, 255, 255))):
        for i in range(n - 1):
            t = i / (n - 1)
            w = width * wd * (0.15 + 0.85 * math.sin(math.pi * min(1, t * 1.15)) ** 0.7)
            d.line([pts[i], pts[i + 1]], fill=col, width=max(1, int(w)))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(width * 0.18)))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(width * 1.2)))


def arc(W, H, x0, y0, x1, y1, bulge, n=60):
    pts = []
    for i in range(n):
        t = i / (n - 1)
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t - math.sin(math.pi * t) * bulge
        pts.append((x, y))
    return pts


def compose(W, H, layout, logo_w, logo_y, seed):
    c = background(W, H, seed)
    fruit_cache = {}
    def get(n):
        if n not in fruit_cache:
            fruit_cache[n] = sprite(n)
        return fruit_cache[n]
    juice_cols = {k: tuple(v["juice"]) if "juice" in v else (255, 120, 60) for k, v in g["FRUITS"].items()}
    # back layer: juice under the sliced fruit
    for i, (name, kind, fx, fy, fs, ang) in enumerate(layout):
        if kind == "cut":
            juice(c, fx * W, fy * H, juice_cols.get(name, (255, 120, 60)), fs * W * 0.9, seed + i)
    for i, (name, kind, fx, fy, fs, ang) in enumerate(layout):
        whole, top, bottom = get(name)
        s = fs * W
        if kind == "whole":
            place(c, whole, fx * W, fy * H, s, ang)
        else:
            off = s * 0.16
            ra = math.radians(ang)
            dx, dy = -math.sin(ra) * off, -math.cos(ra) * off
            place(c, top, fx * W + dx, fy * H + dy, s, ang + 8)
            place(c, bottom, fx * W - dx, fy * H - dy, s, ang - 8)
            # the slash that cut it, along the cut line
            ux, uy = math.cos(ra), -math.sin(ra)
            L = s * 0.95
            blade(c, arc(W, H, fx * W - ux * L, fy * H - uy * L, fx * W + ux * L, fy * H + uy * L, s * 0.06, 24), W * 0.0032)
    lg = logo(logo_w * W / 1200)
    c.alpha_composite(lg, (int(W / 2 - lg.width / 2), int(logo_y * H - lg.height / 2)))
    return c.convert("RGB")


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    names = list(g["FRUITS"].keys())
    print("fruits:", names)
    # (fruit, whole|cut, x, y, size as fraction of width, rotation)
    wide = [
        ("watermelon", "cut", 0.13, 0.30, 0.19, -18),
        ("orange", "whole", 0.28, 0.13, 0.085, 20),
        ("pineapple", "whole", 0.09, 0.74, 0.14, -25),
        ("strawberry", "cut", 0.25, 0.83, 0.10, 30),
        ("kiwi", "whole", 0.36, 0.92, 0.07, 0),
        ("banana", "whole", 0.72, 0.12, 0.12, 35),
        ("apple", "cut", 0.88, 0.30, 0.12, 12),
        ("lemon", "whole", 0.93, 0.80, 0.08, -20),
        ("coconut", "whole", 0.78, 0.86, 0.10, 15),
        ("grapes", "whole", 0.62, 0.91, 0.09, -10),
        ("mango", "cut", 0.84, 0.58, 0.11, -30),
    ]
    wide = [x for x in wide if x[0] in names]
    a = compose(5244, 2950, wide, 0.42, 0.47, 7)
    a.save(os.path.join(out_dir, "FruitSlasher_featured_5244x2950.png"))
    ultra = [
        ("watermelon", "cut", 0.10, 0.34, 0.13, -18),
        ("pineapple", "whole", 0.05, 0.80, 0.10, -25),
        ("orange", "whole", 0.23, 0.15, 0.06, 20),
        ("strawberry", "cut", 0.22, 0.80, 0.07, 30),
        ("kiwi", "whole", 0.32, 0.90, 0.05, 0),
        ("banana", "whole", 0.76, 0.14, 0.085, 35),
        ("apple", "cut", 0.90, 0.32, 0.085, 12),
        ("mango", "cut", 0.86, 0.75, 0.08, -30),
        ("lemon", "whole", 0.96, 0.62, 0.06, -20),
        ("grapes", "whole", 0.69, 0.88, 0.06, -10),
    ]
    ultra = [x for x in ultra if x[0] in names]
    b = compose(3840, 1646, ultra, 0.33, 0.48, 11)
    b.save(os.path.join(out_dir, "FruitSlasher_featured_3840x1646.png"))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "store"))
