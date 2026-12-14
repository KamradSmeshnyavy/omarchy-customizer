#!/usr/bin/env python3
# Asciify: renders an image as ASCII art — monospaced glyphs whose density follows the brightness (wallpapers in the
# look of the Wired rice). Own code; the live, file-free variant is the "ascii" wallpaper look (kamradsmeshnyavy.background,
# shaders/look.frag) — both share the curve: dark and mid tones stay empty, glyphs thicken towards the light.
#
#   asciify.py SOURCE OUT.png [--size 2880x1800] [--cell 8] [--mode color|tone]
#              [--fg '#e0def4'] [--bg '#191724'] [--accent '#ebbcba'] [--font 'CaskaydiaCove Nerd Font Mono']
#
# Without --size the picture is made for the largest monitor Hyprland reports, in physical pixels, and the cell is
# multiplied by its scale. --mode color keeps the picture's colours (lifted a little towards the light), tone paints
# the glyphs from the theme's background through the accent to the foreground.

import argparse
import json
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PAL = None
RAMP = " .'`,:;-~^\"=+<>i!lI?/|)(1}{][rcvunxzjftLCJUYXZO0Qoahkbdpqwm*#MW&8%B@$"


def monitor():
    try:
        mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True).stdout)
        m = max(mons, key=lambda m: m["width"] * m["height"])
        return m["width"], m["height"], float(m.get("scale", 1))
    except (OSError, ValueError, KeyError):
        return 2880, 1800, 1.0


def font_file(name):
    out = subprocess.run(["fc-list", "-f", "%{file}|%{family}|%{style}\n"], capture_output=True, text=True).stdout
    rows = [r.split("|") for r in out.splitlines() if r.count("|") == 2]
    for fam_want in (name, "CaskaydiaCove Nerd Font Mono", "DejaVu Sans Mono"):
        for style in ("SemiBold", "Regular", "Book", ""):
            for f, fam, st in rows:
                if fam_want in fam.split(",") and style in st and "Italic" not in st and "Oblique" not in st:
                    return f
    raise SystemExit("asciify: no monospaced font found")


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def cover(img, w, h):
    k = max(w / img.width, h / img.height)
    img = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS)
    left, top = (img.width - w) // 2, (img.height - h) // 2
    return img.crop((left, top, left + w, top + h))


def recolor(cols, pal):
    """Цвета (…, 3) 0…255 → в палитру темы, как Recolor: смесь двух ближайших цветов палитры по расстоянию
    (мягко — градиенты не рвутся на ступени)."""
    shape = cols.shape
    c = cols.reshape(-1, 3)
    d = ((c[:, None, :] - pal[None, :, :]) ** 2).sum(2)          # (n, k)
    i2 = np.argsort(d, axis=1)[:, :2]
    d1 = np.take_along_axis(d, i2[:, :1], 1)
    d2 = np.take_along_axis(d, i2[:, 1:2], 1)
    w = np.sqrt(d2) / np.maximum(np.sqrt(d1) + np.sqrt(d2), 1e-6)  # ближе к первому — больше его вес
    out = pal[i2[:, 0]] * w + pal[i2[:, 1]] * (1 - w)
    return out.reshape(shape)


def tone(lum, bg, fg, acc):
    """Яркость 0…1 → цвет темы: фон → акцент → текст."""
    k = np.clip(lum, 0, 1)[..., None]
    return np.where(k < 0.5, bg + (acc - bg) * (k * 2), acc + (fg - acc) * ((k - 0.5) * 2))


def density(src, cols, rows, cw, ch, stack, mode, bg, fg, acc):
    """Прежний способ: символ по яркости клетки, один цвет на клетку, фон — цвет темы."""
    small = np.asarray(src.resize((cols, rows), Image.BOX), dtype=np.float32) / 255.0
    lum = small @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    t = np.clip((lum - 0.10) / (0.92 - 0.10), 0, 1)
    t = t * t * (3 - 2 * t)
    idx = np.minimum((t * 16).astype(int), 15)
    col = tone(lum * 1.2, bg, fg, acc) if mode == "tone" else np.clip(small * 1.35 + 0.05, 0, 1) * 255
    if mode == "recolor":
        col = recolor(col, PAL)
    ink = stack[idx]
    px = bg + (col[:, :, None, None, :] - bg) * ink[..., None]
    return px.transpose(0, 2, 1, 3, 4).reshape(rows * ch, cols * cw, 3)


def shaded(src, cols, rows, cw, ch, tiles, mode, bg, fg, acc):
    """Точный способ: каждая клетка — подложка (тёмная часть клетки) и символ (светлая часть), символ подбирается
    по форме: нормированная яркость клетки сравнивается с картами чернил всех глифов (ближайший по сумме квадратов).
    Ровные клетки — плотная текстура по яркости. Так линии, трубы и края читаются, а заливки — фактурные."""
    gw, gh = 8, 16                                         # сетка сравнения внутри клетки
    chars = sorted(tiles)
    G = np.stack([np.asarray(Image.fromarray((tiles[c] * 255).astype(np.uint8)).resize((gw, gh), Image.BOX),
                             dtype=np.float32) / 255.0 for c in chars])            # (n, gh, gw)
    Gf = G.reshape(len(chars), -1)
    gmean = Gf.mean(1)
    rgb = np.asarray(src.resize((cols * gw, rows * gh), Image.BOX), dtype=np.float32) / 255.0
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    P = lum.reshape(rows, gh, cols, gw).transpose(0, 2, 1, 3).reshape(rows * cols, gh * gw)
    C = rgb.reshape(rows, gh, cols, gw, 3).transpose(0, 2, 1, 3, 4).reshape(rows * cols, gh * gw, 3)
    lo, hi = np.percentile(P, 8, axis=1), np.percentile(P, 92, axis=1)
    span = hi - lo
    N = np.clip((P - lo[:, None]) / np.maximum(span[:, None], 1e-3), 0, 1)
    # ближайший глиф по форме: |N - G|² = |N|² - 2 N·G + |G|²
    d = (N * N).sum(1)[:, None] - 2 * N @ Gf.T + (Gf * Gf).sum(1)[None, :]
    best = d.argmin(1)
    # ровные клетки: глиф по средней яркости (плотная фактура), не по шуму
    flat = span < 0.06
    m = P.mean(1)
    order = np.argsort(gmean)
    dens = order[np.minimum((np.clip(m * 0.9, 0, 0.999) * len(order) * 0.55).astype(int), len(order) - 1)]
    best = np.where(flat, dens, best)
    mask = N > 0.5
    cnt_hi = np.maximum(mask.sum(1), 1)[:, None]
    cnt_lo = np.maximum((~mask).sum(1), 1)[:, None]
    col_hi = (C * mask[..., None]).sum(1) / cnt_hi
    col_lo = (C * (~mask)[..., None]).sum(1) / cnt_lo
    mean_c = C.mean(1)
    col_hi = np.where(flat[:, None], np.clip(mean_c * 1.25 + 0.04, 0, 1), col_hi)
    col_lo = np.where(flat[:, None], mean_c * 0.55, col_lo * 0.85)
    if mode == "tone":
        l_hi = col_hi @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
        l_lo = col_lo @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
        fgc, bgc = tone(l_hi * 1.15, bg, fg, acc), tone(l_lo * 0.9, bg, fg, acc)
    else:
        fgc, bgc = np.clip(col_hi * 1.15, 0, 1) * 255, col_lo * 255
        if mode == "recolor":
            fgc, bgc = recolor(fgc, PAL), recolor(bgc, PAL) * 0.9
    ink = np.stack([tiles[chars[b]] for b in range(len(chars))])[best]          # (cells, ch, cw)
    px = bgc[:, None, None, :] + (fgc - bgc)[:, None, None, :] * ink[..., None]
    return px.reshape(rows, cols, ch, cw, 3).transpose(0, 2, 1, 3, 4).reshape(rows * ch, cols * cw, 3)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("source")
    ap.add_argument("out")
    ap.add_argument("--size")
    ap.add_argument("--cell", type=float, default=8)
    ap.add_argument("--mode", choices=["color", "tone", "recolor"], default="color")
    ap.add_argument("--palette", default="", help="recolor: цвета палитры темы через запятую (#rrggbb,…)")
    ap.add_argument("--fg", default="#e0def4")
    ap.add_argument("--bg", default="#191724")
    ap.add_argument("--accent", default="#ebbcba")
    ap.add_argument("--font", default="CaskaydiaCove Nerd Font Mono")
    ap.add_argument("--style", choices=["shaded", "density"], default="shaded",
                    help="shaded: символ по форме клетки, тёмная подложка и светлый символ (точнее); density: только плотность")
    a = ap.parse_args()

    if a.size:
        W, H = (int(v) for v in a.size.lower().split("x"))
        scale = 1.0
    else:
        W, H, scale = monitor()
    cw = max(4, round(a.cell * scale))
    ch = cw * 2
    cols, rows = W // cw, H // ch

    # глифы: высота клетки — кегль, сортировка по доле чернил
    fnt = ImageFont.truetype(font_file(a.font), round(ch * 0.82))
    tiles = {}
    for c in set(RAMP):
        t = Image.new("L", (cw, ch), 0)
        d = ImageDraw.Draw(t)
        l, tp, r, b = d.textbbox((0, 0), c, font=fnt)
        d.text(((cw - (r - l)) / 2 - l, (ch - (b - tp)) / 2 - tp), c, font=fnt, fill=255)
        tiles[c] = np.asarray(t, dtype=np.float32) / 255.0
    ramp = sorted(set(RAMP), key=lambda c: tiles[c].mean())
    picks = [ramp[round(i * (len(ramp) - 1) / 15)] for i in range(16)]
    stack = np.stack([tiles[c] for c in picks])          # (16, ch, cw)

    src = cover(Image.open(a.source).convert("RGB"), cols * cw, rows * ch)
    bg, fg, acc = hex_rgb(a.bg), hex_rgb(a.fg), hex_rgb(a.accent)
    global PAL
    PAL = np.array([hex_rgb(h) for h in a.palette.split(",") if h.strip()] or [bg, fg, acc], dtype=np.float32)
    if a.style == "shaded":
        img = shaded(src, cols, rows, cw, ch, tiles, a.mode, bg, fg, acc)
    else:
        img = density(src, cols, rows, cw, ch, stack, a.mode, bg, fg, acc)
    out = Image.new("RGB", (W, H), tuple(int(v) for v in bg))
    out.paste(Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)), ((W - cols * cw) // 2, (H - rows * ch) // 2))
    out.save(a.out, optimize=True)


if __name__ == "__main__":
    main()
