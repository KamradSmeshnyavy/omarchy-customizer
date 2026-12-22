#!/usr/bin/env python3
"""VT323 HEX — VT323 (Peter Hull, SIL OFL 1.1) для терминала: без лигатур и с кириллицей.

  uv run --with fonttools python3 -I scripts/build-vt323.py VT323-Regular.ttf DotMatrixTerm-Bold.ttf fonts/hex/VT323HEX-Regular.ttf

В VT323 нет кириллицы, рамок и стрелок, а его лигатуры fi / ff рвут моноширинную строку («profi le»). Недостающие знаки
берутся из DotMatrix Term (Terminess с русскими «в д и й»: dotmatrix-pixel.py --term, OFL 1.1) и сжимаются до ячейки VT323: 0.4 кегля против 0.5; жирное начертание — его штрих
после сжатия равен штриху VT323. Рамки и блоки тянутся на всю ячейку, чтобы линии смыкались.
"""
import sys

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

RANGES = [(0x400, 0x52F), (0x2010, 0x205E), (0x20A0, 0x20BF), (0x2116, 0x2116), (0x2190, 0x22FF), (0x2500, 0x25FF)]
CELL = (0x2500, 0x259F)
NAME = "VT323 HEX"

vt, tm = TTFont(sys.argv[1]), TTFont(sys.argv[2])
have, src, glyphs = vt.getBestCmap(), tm.getBestCmap(), tm.getGlyphSet()
adv = vt["hmtx"][have[ord("n")]][0]
sx = adv / tm["hmtx"][src[ord("n")]][0]
h, k = vt["hhea"], tm["hhea"]
cell = (h.ascent - h.descent) / (k.ascent - k.descent)
BASE, SY = 20, 0.9  # низ букв Terminess стоит на 20; высота строчных и прописных сходится с VT323

order, new = vt.getGlyphOrder()[:], {}
for a, b in RANGES:
    for u in range(a, b + 1):
        if u in have or u not in src:
            continue
        box = CELL[0] <= u <= CELL[1]
        m = (sx, 0, 0, cell, 0, h.descent - k.descent * cell) if box else (sx, 0, 0, SY, 0, -BASE * SY)
        rec, pen = DecomposingRecordingPen(glyphs), TTGlyphPen(None)
        glyphs[src[u]].draw(rec)
        rec.replay(TransformPen(pen, m))
        name = f"uni{u:04X}"
        g = pen.glyph()
        vt["glyf"][name] = g
        g.recalcBounds(vt["glyf"])
        vt["hmtx"][name] = (adv, getattr(g, "xMin", 0) or 0)
        new[u] = name
vt.setGlyphOrder(order + [n for n in new.values() if n not in order])
for t in vt["cmap"].tables:
    if t.isUnicode():
        t.cmap.update({u: n for u, n in new.items() if u < 0x10000})
gsub = vt["GSUB"].table
for rec in gsub.FeatureList.FeatureRecord:
    if rec.FeatureTag in ("liga", "dlig"):
        rec.Feature.LookupListIndex, rec.Feature.LookupCount = [], 0
if "DSIG" in vt:
    del vt["DSIG"]
note = "; Cyrillic, box drawing and symbols: Terminess / Terminus Font, Copyright (C) 2020 Dimitar Toshkov Zhekov, SIL OFL 1.1"
for n in vt["name"].names:
    s = str(n)
    if n.nameID == 0:
        n.string = s + note
    elif n.nameID in (1, 4, 16):
        n.string = NAME
    elif n.nameID == 3:
        n.string = s + ";HEX"
    elif n.nameID == 6:
        n.string = "VT323HEX-Regular"
vt.save(sys.argv[3])
print(f"{NAME}: добавлено {len(new)} знаков, ячейка {adv}, строка ×{cell:.3f}")
