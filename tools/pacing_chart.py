# Draws proofs/pacing_old.csv and proofs/pacing_arc.csv (tests/pacing_bot.gd) as
# two strips: enemies alive (grey fill) and intensity (line), waves marked.
from PIL import Image, ImageDraw, ImageFont
import csv
f = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 22)
fs = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 15)
NAMES_ARC = ['暖场', '教学A', '教学B', '加压', '高潮', '休整', 'Boss']
NAMES_OLD = ['波1', '波2', '波3', '波4', '波5', '波6', 'Boss']


def load(p):
    with open(p, encoding='utf-8') as fh:
        r = list(csv.DictReader(fh))
    return [(float(x['t']), int(x['wave']), int(x['phase']), int(x['alive']), float(x['intens'])) for x in r]


old = load('proofs/pacing_old.csv')
arc = load('proofs/pacing_arc.csv')
T = max(old[-1][0], arc[-1][0])
W, H = 1600, 700
im = Image.new('RGB', (W, H), (14, 14, 16))
d = ImageDraw.Draw(im)


def strip(rows, y0, title, names, col):
    d.text((20, y0), title, font=f, fill=(235, 235, 235))
    top, h, x0, x1 = y0 + 40, 220, 70, W - 30
    sx = (x1 - x0) / T
    d.line([(x0, top + h), (x1, top + h)], fill=(70, 70, 70))
    for t, w, ph, alive, k in rows:
        x = x0 + t * sx
        a = min(1.0, alive / 25.0)
        d.line([(x, top + h), (x, top + h - a * h)], fill=(55, 55, 60), width=2)
    pts = [(x0 + t * sx, top + h - k * h) for t, w, ph, alive, k in rows]
    d.line(pts, fill=col, width=3)
    last = -2
    for t, w, ph, alive, k in rows:
        if w != last and w >= 0:
            x = x0 + t * sx
            d.line([(x, top), (x, top + h)], fill=(90, 90, 90))
            d.text((x + 4, top + h + 6), names[min(w, 6)], font=fs, fill=(170, 170, 170))
            last = w


strip(old, 10, '旧：第 1 章（灰色柱 = 场上敌人数，线 = 强度）', NAMES_OLD, (160, 160, 160))
strip(arc, 350, '新：第 1 章长波浪（实测，机器人代打）', NAMES_ARC, (255, 90, 70))
im.save('proofs/pacing_chart.png')
print('chart ok')
