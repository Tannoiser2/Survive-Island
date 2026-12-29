#!/usr/bin/env python3
"""Ritaglia dai regolamenti del modulo (PDF) le illustrazioni usate nel regolamento illustrato e i ritratti.
Uso: python3 tools/immagini_regolamento.py <pdf regolamento base> <pdf Monster Pack>
Serve pdftoppm (poppler)."""
import os, subprocess, sys, tempfile
from PIL import Image, ImageDraw
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
O = R + '/assets/img/regole/'
os.makedirs(O, exist_ok=True)
t = tempfile.mkdtemp()
subprocess.run(['pdftoppm', '-r', '280', '-jpeg', '-f', '3', '-l', '7', sys.argv[1], t + '/b'], check=True)
subprocess.run(['pdftoppm', '-r', '300', '-jpeg', '-f', '4', '-l', '6', sys.argv[2], t + '/m'], check=True)
b = lambda n: Image.open(f'{t}/b-{n}.jpg')
m = lambda n: Image.open(f'{t}/m-{n}.jpg')
def cr(im, box, k, nome, w=None, taglia=(0, 0)):
    c = im.crop(tuple(int(v * k) for v in box))
    if w and c.size[0] > w:
        c = c.resize((w, int(c.size[1] * w / c.size[0])), Image.LANCZOS)
    W, H = c.size
    c = c.crop((0, int(H * taglia[0]), W, int(H * (1 - taglia[1]))))
    c.convert('RGB').save(O + nome, quality=88)
cr(b(3), (110, 150, 1250, 700), 2.0, 'preparazione.jpg', 1400)
cr(b(4), (575, 895, 1230, 1168), 2.0, 'esempio_azione.jpg', 1100)
cr(b(4), (165, 860, 470, 1180), 2.0, 'foto_esploratori.jpg', 600, (0.05, 0))
cr(b(5), (600, 1050, 1215, 1225), 2.0, 'esempio_punti.jpg', 1100)
cr(b(7), (120, 280, 645, 690), 2.0, 'turno_valido.jpg', 1000, (0.05, 0))
cr(b(7), (120, 730, 645, 905), 2.0, 'turno_non_valido.jpg', 1000)
cr(b(7), (120, 955, 520, 1100), 2.0, 'turno_non_valido2.jpg', 900)
cr(b(6), (128, 428, 298, 600), 2.0, 'serpente.jpg', 400, (0, 0.16))
cr(b(6), (788, 433, 930, 578), 2.0, 'squalo.jpg', 400)
cr(b(6), (137, 672, 288, 822), 2.0, 'kaiju.jpg', 400)
cr(m(4), (104, 338, 185, 418), 2.144, 'balena.jpg', 400)
cr(m(4), (104, 458, 188, 548), 2.144, 'pterodattilo.jpg', 400, (0, 0.13))
cr(m(4), (106, 618, 188, 703), 2.144, 'kraken.jpg', 400, (0, 0.13))
cr(m(6), (140, 655, 250, 770), 2.144, 'foto_kraken.jpg', 500)
cr(m(6), (345, 650, 460, 770), 2.144, 'foto_pterodattilo.jpg', 500)
COL = {'serpente': (179, 34, 46), 'kraken': (179, 34, 46), 'squalo': (47, 154, 58), 'pterodattilo': (47, 154, 58), 'kaiju': (45, 95, 168), 'balena': (45, 95, 168)}
for nome, col in COL.items():
    c = Image.open(O + nome + '.jpg').convert('RGB')
    w, h = c.size
    k = min(w, h)
    c = c.crop(((w - k) // 2, (h - k) // 2, (w + k) // 2, (h + k) // 2)).resize((256, 256), Image.LANCZOS)
    c.save(f'{R}/assets/img/ritratti/{nome}.jpg', quality=90)
    g = Image.new('RGBA', (256, 256), (0, 0, 0, 0))
    mk = Image.new('L', (256, 256), 0)
    ImageDraw.Draw(mk).ellipse((10, 10, 245, 245), fill=255)
    g.paste(c, (0, 0), mk)
    d = ImageDraw.Draw(g)
    d.ellipse((6, 6, 249, 249), outline=col + (255,), width=16)
    d.ellipse((4, 4, 251, 251), outline=(30, 20, 10, 255), width=4)
    g.save(f'{R}/assets/img/ritratti/gettone_{nome}.png')
print('illustrazioni pronte')
